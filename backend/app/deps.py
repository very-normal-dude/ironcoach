from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from sqlalchemy.orm import Session

from app import models
from app.database import get_db
from app.security import decode_session

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/auth/login")


def get_current_user(
    token: str = Depends(oauth2_scheme), db: Session = Depends(get_db)
) -> models.User:
    claims = decode_session(token)
    user = db.get(models.User, claims[0]) if claims else None
    if user is None or user.auth_version != claims[1]:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired token",
            headers={"WWW-Authenticate": "Bearer"},
        )
    if user.age is not None and user.age < 18:
        raise HTTPException(status_code=403, detail="Minimum age is 18")
    return user


def require_adult(user: models.User) -> None:
    if user.age is None or user.age < 18:
        raise HTTPException(status_code=403, detail="Confirm age in profile before using the coach")
