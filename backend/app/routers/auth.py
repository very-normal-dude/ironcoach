import re
from collections.abc import Callable

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Request, Response, status
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from fastapi.routing import APIRoute
from fastapi.security import OAuth2PasswordRequestForm
from sqlalchemy import delete, select, update
from sqlalchemy.orm import Session

from app import models, schemas
from app.database import get_db
from app.deps import get_current_user
from app.security import create_access_token, hash_password, verify_password

from app.services import password_reset
from app.services.reset_mail import deliver_reset_mail, get_reset_mailer


class ResetRoute(APIRoute):
    def get_route_handler(self):
        handler = super().get_route_handler()

        async def redact_invalid_input(request: Request) -> Response:
            try:
                return await handler(request)
            except RequestValidationError as exc:
                errors = [
                    {field: error[field] for field in ("loc", "msg", "type")}
                    for error in exc.errors()
                ]
                return JSONResponse(status_code=422, content={"detail": errors})

        return redact_invalid_input


reset_router = APIRouter(route_class=ResetRoute)
router = APIRouter(prefix="/auth", tags=["auth"])


@router.post("/register", response_model=schemas.UserOut, status_code=status.HTTP_201_CREATED)
def register(data: schemas.UserCreate, db: Session = Depends(get_db)):
    if len(data.password.encode("utf-8")) > 72:
        raise HTTPException(status_code=422, detail="Password must be at most 72 UTF-8 bytes")
    email = data.email.lower()
    if db.scalar(select(models.User).where(models.User.email == email)):
        raise HTTPException(status_code=409, detail="Email already registered")
    user = models.User(
        email=email, age=data.age, password_hash=hash_password(data.password), display_name=data.display_name
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    return user


@router.post("/login", response_model=schemas.Token)
def login(form: OAuth2PasswordRequestForm = Depends(), db: Session = Depends(get_db)):
    # NOTE: OAuth2 login expects FORM data with fields "username" (the email) and "password".
    user = db.scalar(select(models.User).where(models.User.email == form.username.lower()))
    if user is None or not verify_password(form.password, user.password_hash):
        raise HTTPException(status_code=401, detail="Incorrect email or password")
    if user.age is not None and user.age < 18:
        raise HTTPException(status_code=403, detail="Minimum age is 18")
    return schemas.Token(access_token=create_access_token(user.id, user.auth_version))


@router.get("/me", response_model=schemas.UserOut)
def read_me(user: models.User = Depends(get_current_user)):
    return user


@router.patch("/me", response_model=schemas.UserOut)
def update_me(
    data: schemas.UserProfileUpdate,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if "age" in data.model_fields_set and data.age is None:
        raise HTTPException(status_code=422, detail="Age cannot be cleared")
    for field, value in data.model_dump(exclude_unset=True).items():
        setattr(user, field, value)
    db.commit()
    db.refresh(user)
    return user


@reset_router.post("/password-reset/request", status_code=202, response_model=schemas.PasswordResetAccepted)
def request_password_reset(
    data: schemas.PasswordResetRequest,
    request: Request,
    background_tasks: BackgroundTasks,
    db: Session = Depends(get_db),
    mailer: Callable[[str, str], None] = Depends(get_reset_mailer),
):
    """Request or resend a six-digit code. Acceptance is independent of account existence."""
    email = data.email.lower()
    code = password_reset.issue(db, email, request.client.host if request.client else "unknown")
    if code is not None:
        background_tasks.add_task(deliver_reset_mail, mailer, email, code)
    return schemas.PasswordResetAccepted(message="If the account exists, a reset code will be sent.")


@reset_router.post(
    "/password-reset/confirm",
    status_code=204,
    responses={400: {"description": "Invalid password, or invalid, expired or unavailable code"}},
)
def confirm_password_reset(
    data: schemas.PasswordResetConfirm,
    request: Request,
    db: Session = Depends(get_db),
):
    """Consume the code, replace the password and revoke existing access tokens."""
    code = data.code.get_secret_value()
    password = data.new_password.get_secret_value()
    if not 8 <= len(password) <= 64 or len(password.encode("utf-8")) > 72:
        raise HTTPException(status_code=400, detail="Invalid new password")
    ip = request.client.host if request.client else "unknown"
    if not re.fullmatch(r"[0-9]{6}", code) or not password_reset.confirm(
        db, data.email.lower(), ip, code, password
    ):
        raise HTTPException(status_code=400, detail="Invalid or expired reset code")


@reset_router.post("/change-password", response_model=schemas.Token, responses={
    400: {"description": "Incorrect current password"},
    409: {"description": "Password unchanged"},
})
def change_password(
    data: schemas.PasswordChange,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Replace the password and return a fresh token, revoking all old tokens."""
    current = data.current_password.get_secret_value()
    password = data.new_password.get_secret_value()
    if len(password.encode("utf-8")) > 72:
        raise HTTPException(status_code=422, detail="Invalid new password")
    if not verify_password(current, user.password_hash):
        raise HTTPException(status_code=400, detail="Incorrect current password")
    if current == password:
        raise HTTPException(status_code=409, detail="Choose a different password")

    user_id, version = user.id, user.auth_version
    new_hash = hash_password(password)
    challenge = models.PasswordResetCode
    db.execute(delete(challenge).where(challenge.user_id == user_id))
    changed = db.execute(
        update(models.User)
        .where(models.User.id == user_id, models.User.auth_version == version)
        .values(password_hash=new_hash, auth_version=version + 1)
    )
    if changed.rowcount != 1:
        db.rollback()
        raise HTTPException(status_code=401, detail="Invalid or expired token")
    db.commit()
    return schemas.Token(access_token=create_access_token(user_id, version + 1))


router.include_router(reset_router)
