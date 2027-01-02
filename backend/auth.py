"""Who owns a request: a signed-in Google user, or a guest identified by a random per-install ID."""
import os
import re
from typing import NamedTuple, Optional

from fastapi import Header, HTTPException
from google.auth import exceptions as google_errors
from google.auth.transport import requests as google_requests
from google.oauth2 import id_token

import database as db


class Owner(NamedTuple):
    user_id: Optional[int]
    guest_id: str
    email: str = ""
    name: str = ""


def auth_enabled() -> bool:
    return bool(os.getenv("GOOGLE_CLIENT_ID"))


def current_owner(authorization: str = Header(""), x_device_id: str = Header("")) -> Owner:
    guest_id = x_device_id if re.fullmatch(r"[A-Za-z0-9-]{16,64}", x_device_id) else ""
    # Without GOOGLE_CLIENT_ID the server is guest-only and ignores Authorization.
    if authorization and auth_enabled():
        scheme, _, token = authorization.partition(" ")
        if scheme.lower() != "bearer" or not token:
            raise HTTPException(401, "Invalid Google token")
        try:
            # Checks signature, expiry, issuer and audience.
            claims = id_token.verify_oauth2_token(token, google_requests.Request(), os.getenv("GOOGLE_CLIENT_ID"))
        except google_errors.TransportError:
            raise HTTPException(503, "Cannot reach Google to verify the sign-in")
        except (ValueError, google_errors.GoogleAuthError):
            # Never fall back to guest here: data would be saved in the wrong place.
            raise HTTPException(401, "Invalid Google token")
        email, name = claims.get("email", ""), claims.get("name", "")
        return Owner(db.upsert_user(claims["sub"], email, name), guest_id, email, name)
    if guest_id:
        db.adopt_legacy(guest_id)
    return Owner(None, guest_id)
