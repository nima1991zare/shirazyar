import hashlib
import hmac
import secrets
from dataclasses import dataclass

from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerificationError
from fastapi import Depends, HTTPException, Request, status
from fastapi.security import (
    HTTPAuthorizationCredentials,
    HTTPBasic,
    HTTPBasicCredentials,
    HTTPBearer,
)
from sqlalchemy import select
from sqlalchemy.orm import Session

from .config import Settings
from .db import get_db
from .models import User

bearer = HTTPBearer(auto_error=False)
basic = HTTPBasic(auto_error=False)
password_hasher = PasswordHasher()


def require_secret(settings: Settings) -> str:
    if len(settings.secret_key) < 32:
        raise HTTPException(
            status.HTTP_503_SERVICE_UNAVAILABLE, "security configuration unavailable"
        )
    return settings.secret_key


def keyed_hash(value: str, secret: str) -> str:
    return hmac.new(secret.encode(), value.encode(), hashlib.sha256).hexdigest()


def plain_hash(value: str) -> str:
    return hashlib.sha256(value.encode()).hexdigest()


def issue_user_token() -> str:
    return secrets.token_urlsafe(48)


def current_user(
    request: Request,
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer),
    db: Session = Depends(get_db),
) -> User:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "authentication required")
    user = db.scalar(
        select(User).where(User.token_hash == plain_hash(credentials.credentials))
    )
    if user is None or not user.is_active:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "invalid credentials")
    return user


@dataclass(frozen=True)
class AdminPrincipal:
    username: str
    role: str = "admin"


def admin_principal(
    request: Request,
    credentials: HTTPBasicCredentials | None = Depends(basic),
) -> AdminPrincipal:
    settings: Settings = request.app.state.settings
    if not settings.admin_username or not settings.admin_password_hash:
        raise HTTPException(
            status.HTTP_503_SERVICE_UNAVAILABLE, "admin authentication unavailable"
        )
    valid_user = credentials is not None and secrets.compare_digest(
        credentials.username.encode(), settings.admin_username.encode()
    )
    valid_password = False
    if credentials is not None:
        try:
            valid_password = password_hasher.verify(
                settings.admin_password_hash, credentials.password
            )
        except (VerificationError, InvalidHashError):
            valid_password = False
    if not (valid_user and valid_password):
        raise HTTPException(
            status.HTTP_401_UNAUTHORIZED,
            "invalid admin credentials",
            headers={
                "WWW-Authenticate": 'Basic realm="ShirazYar Admin", charset="UTF-8"'
            },
        )
    return AdminPrincipal(settings.admin_username)


def require_admin(
    principal: AdminPrincipal = Depends(admin_principal),
) -> AdminPrincipal:
    if principal.role != "admin":
        raise HTTPException(status.HTTP_403_FORBIDDEN, "insufficient role")
    return principal


def csrf_token(settings: Settings, username: str) -> str:
    return keyed_hash(f"admin-csrf:{username}", require_secret(settings))


def verify_admin_mutation(
    request: Request, submitted: str, principal: AdminPrincipal
) -> None:
    settings: Settings = request.app.state.settings
    expected = csrf_token(settings, principal.username)
    cookie = request.cookies.get("admin_csrf", "")
    if (
        not cookie
        or not submitted
        or not secrets.compare_digest(cookie, expected)
        or not secrets.compare_digest(submitted, expected)
    ):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "invalid CSRF token")
    if not settings.admin_origin or request.headers.get(
        "origin"
    ) != settings.admin_origin.rstrip("/"):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "invalid request origin")
