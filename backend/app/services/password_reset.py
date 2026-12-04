"""Password recovery state shared by all API workers."""
import hmac
import secrets
import time

from sqlalchemy import delete, select, update
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.dialects.sqlite import insert as sqlite_insert
from sqlalchemy.orm import Session

from app.config import settings
from app.models import PasswordResetCode, PasswordResetLimit, User
from app.security import hash_password

CODE_TTL = 600
CODE_ATTEMPTS = 5


def digest(*parts: str) -> str:
    key = settings.secret_key.get_secret_value().encode()
    message = "\0".join(("ironcoach-password-reset-v1", *parts)).encode()
    return hmac.digest(key, message, "sha256").hex()


def insert(db: Session, model):
    return (sqlite_insert if db.get_bind().dialect.name == "sqlite" else pg_insert)(model)


def charge(db: Session, key: str, now: int, limit: int, window: int) -> bool:
    bucket = PasswordResetLimit
    result = db.execute(
        insert(db, bucket).values(key=key, count=1, expires_at=now + window)
        .on_conflict_do_update(
            index_elements=[bucket.key],
            set_={"count": bucket.count + 1},
            where=bucket.count < limit,
        )
        .returning(bucket.count)
    )
    return result.scalar_one_or_none() is not None


def allow(db: Session, action: str, email: str, ip: str) -> bool:
    now = int(time.time())
    bucket = PasswordResetLimit
    # Expired buckets contain only keyed identifiers. Remove them on the next
    # request after expiry so the table does not grow with historical traffic.
    db.execute(delete(bucket).where(bucket.expires_at <= now))
    ip_limit, account_limit = (20, 5) if action == "issue" else (60, 15)
    return (
        charge(db, digest(action, "ip", ip), now, ip_limit, 3600)
        and (action != "issue" or charge(db, digest("resend", email), now, 1, 60))
        and charge(db, digest(action, "account", email), now, account_limit, 3600)
    )


def issue(db: Session, email: str, ip: str) -> str | None:
    code = None
    if allow(db, "issue", email, ip):
        user_id = db.scalar(select(User.id).where(User.email == email))
        if user_id is not None:
            challenge = PasswordResetCode
            previous = db.scalar(select(challenge.digest).where(challenge.user_id == user_id))
            while True:
                code = f"{secrets.randbelow(1_000_000):06d}"
                code_digest = digest("code", str(user_id), code)
                if code_digest != previous:
                    break
            values = {"digest": code_digest, "expires_at": int(time.time()) + CODE_TTL, "attempts": 0}
            db.execute(
                insert(db, challenge).values(user_id=user_id, **values)
                .on_conflict_do_update(index_elements=[challenge.user_id], set_=values)
            )
    db.commit()
    return code


def confirm(db: Session, email: str, ip: str, code: str, password: str) -> bool:
    if not allow(db, "confirm", email, ip):
        db.commit()
        return False

    challenge = PasswordResetCode
    user_id = select(User.id).where(User.email == email).scalar_subquery()
    # The update locks the challenge until commit. Competing confirmations
    # and resends cannot reuse the row after a successful reset deletes it.
    row = db.execute(
        update(challenge)
        .where(
            challenge.user_id == user_id,
            challenge.expires_at > int(time.time()),
            challenge.attempts < CODE_ATTEMPTS,
        )
        .values(attempts=challenge.attempts + 1)
        .returning(challenge.user_id, challenge.digest)
    ).one_or_none()
    if row is None or not hmac.compare_digest(row.digest, digest("code", str(row.user_id), code)):
        db.commit()
        return False

    db.execute(
        update(User).where(User.id == row.user_id)
        .values(password_hash=hash_password(password), auth_version=User.auth_version + 1)
    )
    db.execute(delete(challenge).where(challenge.user_id == row.user_id))
    db.commit()
    return True
