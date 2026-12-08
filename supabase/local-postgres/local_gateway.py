"""A stand-in for the Supabase address, for REVIEWING THE APPS ON THIS COMPUTER.

    python supabase/local-postgres/local_gateway.py

Listens on 127.0.0.1:3100 (an Android emulator reaches it as 10.0.2.2:3100).
`/rest/v1` goes to the local PostgREST on 3000. `/auth/v1` is NOT Supabase
authentication: it signs in the fixture accounts of review_fixtures.py with one
shared fixture password and any six-digit two-step code, and signs tokens with
the local development secret, which no hosted project accepts. No storage and no
Realtime (the dashboards fall back to polling).

Run the apps against it with:
    APP_ENV=development, SUPABASE_URL=http://localhost:3100,
    SUPABASE_PUBLISHABLE_KEY=local-fixture-key
"""

import base64
import hashlib
import hmac
import json
import time
import urllib.error
import urllib.request
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

import psycopg

import dev_token

PORT = 3100
REST = "http://127.0.0.1:3000"
PASSWORD = "fixture-password-1"
FACTOR_FOR = "fixture-admin@example.test"
FORWARD = ("content-type", "accept", "prefer", "range", "range-unit",
           "accept-profile", "content-profile", "x-thanawia-catalog")


def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def claims_of(jwt):
    try:
        head, body, signature = jwt.split(".")
        expected = hmac.new(dev_token.SECRET.encode(), f"{head}.{body}".encode(), hashlib.sha256)
        if not hmac.compare_digest(signature, b64(expected.digest())):
            return None
        return json.loads(base64.urlsafe_b64decode(body + "=" * (-len(body) % 4)))
    except ValueError:
        return None


def sign(payload):
    head = b64(json.dumps({"alg": "HS256", "typ": "JWT"}).encode())
    body = b64(json.dumps(payload).encode())
    signature = hmac.new(dev_token.SECRET.encode(), f"{head}.{body}".encode(), hashlib.sha256)
    return f"{head}.{body}.{b64(signature.digest())}"


def find_user(where, value):
    with psycopg.connect(host="127.0.0.1", port=54399, user="postgres", dbname="thanawia_test") as c:
        return c.execute(
            f"select id::text, email, created_at from auth.users where {where} = %s", (value,)
        ).fetchone()


def user_json(row):
    uid, email, created = row
    stamp = (created.isoformat() if created else "2026-01-01T00:00:00+00:00")
    factors = []
    if email == FACTOR_FOR:
        factors.append({
            "id": str(uuid.uuid5(uuid.NAMESPACE_URL, uid)), "friendly_name": "Fixture",
            "factor_type": "totp", "status": "verified", "created_at": stamp, "updated_at": stamp,
        })
    return {
        "id": uid, "aud": "authenticated", "role": "authenticated", "email": email,
        "email_confirmed_at": stamp, "created_at": stamp, "updated_at": stamp,
        "app_metadata": {"provider": "email"}, "user_metadata": {}, "factors": factors,
    }


def session_for(row, aal="aal1"):
    now = int(time.time())
    methods = [{"method": "password", "timestamp": now}]
    if aal == "aal2":
        methods.insert(0, {"method": "totp", "timestamp": now})
    token = sign({
        "sub": row[0], "email": row[1], "role": "authenticated", "aud": "authenticated",
        "aal": aal, "amr": methods, "session_id": str(uuid.uuid4()),
        "iat": now, "exp": now + 8 * 3600,
    })
    refresh = sign({"sub": row[0], "refresh": True, "aal": aal})
    return {
        "access_token": token, "token_type": "bearer", "expires_in": 8 * 3600,
        "expires_at": now + 8 * 3600, "refresh_token": refresh, "user": user_json(row),
    }


class Gateway(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):
        print("%s %s -> %s" % (self.command, self.path.split("?")[0], args[1]), flush=True)

    def reply(self, status, body=None, headers=None):
        data = b"" if body is None else (body if isinstance(body, bytes) else json.dumps(body).encode())
        self.send_response(status)
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Expose-Headers", "Content-Range, Content-Profile")
        for name, value in (headers or {}).items():
            self.send_header(name, value)
        if body is not None and not (headers and "Content-Type" in headers):
            self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(data)

    def body(self):
        return self.rfile.read(int(self.headers.get("Content-Length") or 0))

    def bearer(self):
        value = self.headers.get("Authorization", "")
        return value[7:] if value.lower().startswith("bearer ") else ""

    def do_OPTIONS(self):
        self.reply(204, headers={
            "Access-Control-Allow-Methods": "GET, POST, PUT, PATCH, DELETE, HEAD, OPTIONS",
            "Access-Control-Allow-Headers": self.headers.get("Access-Control-Request-Headers", "*"),
            "Access-Control-Max-Age": "600",
        })

    def handle_any(self):
        parts = urlsplit(self.path)
        raw = self.body()
        if parts.path.startswith("/rest/v1"):
            return self.proxy(parts, raw)
        if parts.path.startswith("/auth/v1"):
            return self.auth(parts.path[len("/auth/v1"):], parse_qs(parts.query), raw)
        self.reply(404, {"message": "not part of the local fixture gateway"})

    do_GET = do_POST = do_PUT = do_PATCH = do_DELETE = do_HEAD = handle_any

    def auth(self, path, query, raw):
        data = json.loads(raw or b"{}")
        denied = {"code": 400, "error_code": "invalid_credentials", "msg": "Invalid login credentials"}
        if path == "/token" and query.get("grant_type") == ["password"]:
            row = find_user("lower(email)", str(data.get("email", "")).lower())
            if not row or data.get("password") != PASSWORD:
                return self.reply(400, denied)
            return self.reply(200, session_for(row))
        if path == "/token" and query.get("grant_type") == ["refresh_token"]:
            claims = claims_of(data.get("refresh_token", ""))
            row = claims and claims.get("refresh") and find_user("id::text", claims["sub"])
            return self.reply(200, session_for(row, claims["aal"])) if row else self.reply(400, denied)
        claims = claims_of(self.bearer())
        row = claims and find_user("id::text", claims["sub"])
        if path == "/logout":
            return self.reply(204)
        if not row:
            return self.reply(401, {"code": 401, "msg": "not signed in"})
        if path == "/user" and self.command == "GET":
            return self.reply(200, user_json(row))
        if path.startswith("/factors/") and path.endswith("/challenge"):
            return self.reply(200, {"id": str(uuid.uuid4()), "type": "totp",
                                    "expires_at": int(time.time()) + 300})
        if path.startswith("/factors/") and path.endswith("/verify"):
            code = str(data.get("code", ""))
            if len(code) == 6 and code.isdigit():
                return self.reply(200, session_for(row, "aal2"))
            return self.reply(400, {"code": 400, "error_code": "mfa_verification_failed",
                                    "msg": "Invalid TOTP code entered"})
        self.reply(404, {"message": "not part of the local fixture gateway"})

    def proxy(self, parts, raw):
        url = REST + parts.path[len("/rest/v1"):] + (("?" + parts.query) if parts.query else "")
        request = urllib.request.Request(url, data=raw or None, method=self.command)
        for name in FORWARD:
            if self.headers.get(name):
                request.add_header(name, self.headers[name])
        # The publishable key is not a token: such a request is a visitor's.
        if claims_of(self.bearer()):
            request.add_header("Authorization", "Bearer " + self.bearer())
        try:
            with urllib.request.urlopen(request) as response:
                status, headers, body = response.status, response.headers, response.read()
        except urllib.error.HTTPError as error:
            status, headers, body = error.code, error.headers, error.read()
        except urllib.error.URLError:
            return self.reply(503, {"message": "the local PostgREST is not running"})
        keep = {k: headers[k] for k in ("Content-Type", "Content-Range", "Content-Profile") if headers[k]}
        self.reply(status, body, keep)


if __name__ == "__main__":
    print(f"LOCAL FIXTURE GATEWAY on http://127.0.0.1:{PORT} (not Supabase)", flush=True)
    ThreadingHTTPServer(("127.0.0.1", PORT), Gateway).serve_forever()
