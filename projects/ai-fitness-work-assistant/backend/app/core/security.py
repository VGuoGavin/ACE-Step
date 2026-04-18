import hashlib
import hmac
import re
from datetime import datetime, timedelta, timezone

from jose import JWTError, jwt
from passlib.context import CryptContext

from app.core.config import settings

pwd_context = CryptContext(
    schemes=["argon2", "bcrypt"],
    deprecated="auto",
    argon2__memory_cost=65536,
    argon2__time_cost=3,
    argon2__parallelism=2,
)

LEGACY_HEX_RE = re.compile(r"^[a-f0-9]{64}$")


def hash_password(password: str) -> str:
    return pwd_context.hash(password, scheme=settings.password_scheme)


def verify_legacy_password(plain_password: str, hashed_password: str) -> bool:
    calc = hashlib.sha256((settings.jwt_secret + plain_password).encode()).hexdigest()
    return hmac.compare_digest(calc, hashed_password)


def verify_password(plain_password: str, hashed_password: str) -> bool:
    if LEGACY_HEX_RE.match(hashed_password):
        return verify_legacy_password(plain_password, hashed_password)
    return pwd_context.verify(plain_password, hashed_password)


def needs_rehash(hashed_password: str) -> bool:
    if LEGACY_HEX_RE.match(hashed_password):
        return True
    return pwd_context.needs_update(hashed_password)


def create_access_token(subject: str, expires_minutes: int = 60 * 24) -> str:
    expire = datetime.now(timezone.utc) + timedelta(minutes=expires_minutes)
    payload = {"sub": subject, "exp": expire}
    return jwt.encode(payload, settings.jwt_secret, algorithm="HS256")


def decode_access_token(token: str) -> str:
    try:
        payload = jwt.decode(token, settings.jwt_secret, algorithms=["HS256"])
        sub = payload.get("sub")
        if not sub:
            raise ValueError("invalid token subject")
        return sub
    except JWTError as exc:
        raise ValueError("invalid token") from exc
