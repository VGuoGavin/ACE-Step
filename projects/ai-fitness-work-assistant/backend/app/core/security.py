from datetime import datetime, timedelta, timezone
import hashlib
import hmac
from jose import jwt, JWTError
from app.core.config import settings


def hash_password(password: str) -> str:
    return hashlib.sha256((settings.jwt_secret + password).encode()).hexdigest()


def verify_password(plain_password: str, hashed_password: str) -> bool:
    calc = hash_password(plain_password)
    return hmac.compare_digest(calc, hashed_password)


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
