"""A signed token for the LOCAL REST API (HS256, the local jwt-secret).

    python supabase/local-postgres/dev_token.py <user uuid>

The secret is the local development secret from postgrest.conf; the token is
worthless anywhere else. Never use this with a hosted project.
"""

import base64
import hashlib
import hmac
import json
import os
import sys
import time

SECRET = os.environ.get(
    "THANAWIA_TEST_JWT_SECRET",
    "local-development-only-secret-not-used-anywhere-else-0001",
)


def _b64(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def token(user_id: str, role: str = "authenticated", hours: int = 12) -> str:
    header = _b64(json.dumps({"alg": "HS256", "typ": "JWT"}).encode())
    payload = _b64(json.dumps({
        "sub": user_id, "role": role, "exp": int(time.time()) + hours * 3600,
    }).encode())
    signature = hmac.new(SECRET.encode(), f"{header}.{payload}".encode(), hashlib.sha256).digest()
    return f"{header}.{payload}.{_b64(signature)}"


if __name__ == "__main__":
    print(token(sys.argv[1]))
