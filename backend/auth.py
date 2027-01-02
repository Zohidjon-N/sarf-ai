"""Who owns a request: a signed-in Google user, or a guest identified by a random per-install ID."""
import logging
import os
import re
from typing import NamedTuple, Optional

from fastapi import Header, HTTPException
from google.auth import exceptions as google_errors
from google.auth.transport import requests as google_requests
from google.oauth2 import id_token

import database as db

log = logging.getLogger("uvicorn.error")


class Owner(NamedTuple):
    user_id: Optional[int]
    guest_id: str
    email: str = ""
    name: str = ""


def client_id() -> str:
    # Secrets pasted into a hosting dashboard often carry spaces, newlines or quotes.
    return os.getenv("GOOGLE_CLIENT_ID", "").strip().strip("\"'").strip()


def auth_enabled() -> bool:
    return bool(client_id())


def current_owner(authorization: str = Header(""), x_device_id: str = Header("")) -> Owner:
    """For data endpoints. Never creates an account, so a deleted one cannot come back by accident."""
    return _owner(authorization, x_device_id, register=False)


def registering_owner(authorization: str = Header(""), x_device_id: str = Header("")) -> Owner:
    """For /me, which the app calls when the user signs in: creates the account if needed."""
    return _owner(authorization, x_device_id, register=True)


def _owner(authorization: str, x_device_id: str, register: bool) -> Owner:
    guest_id = x_device_id if re.fullmatch(r"[A-Za-z0-9-]{16,64}", x_device_id) else ""
    # Without GOOGLE_CLIENT_ID the server is guest-only and ignores Authorization.
    if authorization and auth_enabled():
        scheme, _, token = authorization.partition(" ")
        if scheme.lower() != "bearer" or not token:
            raise HTTPException(401, "Invalid Google token")
        try:
            # Checks signature, expiry, issuer and audience.
            claims = id_token.verify_oauth2_token(
                token, google_requests.Request(), client_id(), clock_skew_in_seconds=10)
        except google_errors.TransportError:
            raise HTTPException(503, "Cannot reach Google to verify the sign-in")
        except (ValueError, google_errors.GoogleAuthError) as error:
            # Say why, without ever logging the token (some parse errors quote it).
            reason = str(error)
            safe = reason.startswith(("Token ", "Could not verify", "Wrong issuer"))
            log.warning("Google sign-in rejected: %s", reason if safe else type(error).__name__)
            # Never fall back to guest here: data would be saved in the wrong place.
            raise HTTPException(401, "Invalid Google token")
        email, name = claims.get("email", ""), claims.get("name", "")
        user_id = db.upsert_user(claims["sub"], email, name) if register else db.find_user(claims["sub"])
        if user_id is None:
            raise HTTPException(401, "Google account not registered. Sign in again.")
        return Owner(user_id, guest_id, email, name)
    if guest_id:
        db.adopt_legacy(guest_id)
    return Owner(None, guest_id)
