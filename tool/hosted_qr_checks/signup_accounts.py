"""Creates DISPOSABLE fictional accounts on the hosted DEVELOPMENT project with the
public sign-up endpoint (publishable key only). Never an administrator. The
passwords and tokens are kept only in a scratch file outside the repository.
Prints ids and roles, never secrets."""
import json
import os
import secrets
import sys
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SCRATCH = os.path.join(ROOT, "env")
cfg = json.load(open(os.path.join(ROOT, "env", "supabase.json")))
URL, KEY = cfg["SUPABASE_URL"], cfg["SUPABASE_PUBLISHABLE_KEY"]
run = secrets.token_hex(3)


def post(path, body):
    req = urllib.request.Request(URL + path, data=json.dumps(body).encode(), method="POST",
                                 headers={"apikey": KEY, "Content-Type": "application/json"})
    try:
        return json.load(urllib.request.urlopen(req, timeout=30))
    except urllib.error.HTTPError as e:
        return {"error": e.code, "body": e.read().decode()[:300]}


roles = ["owner", "staff", "otherstaff", "teacher", "teacher2", "studenta", "studentb", "studentc"]
accounts = {}
for i, r in enumerate(roles):
    email = f"qvhost-{run}-{r}@example.test"
    password = secrets.token_urlsafe(18)
    meta = {"full_name": f"QV Host {r}"}
    if r.startswith("student"):
        meta = {"account_kind": "student", "first_name": "Qv", "second_name": "Host", "last_name": r.upper(),
                "date_of_birth": "2010-05-03", "area_id": "shoubra", "system_id": "thanaweya-amma",
                "grade_id": "secondary-3", "track_id": "ta-science",
                "whatsapp_number": "0109" + run[:3].translate(str.maketrans("abcdef", "123456")) + f"{i:04d}"}
    out = post("/auth/v1/signup", {"email": email, "password": password, "data": meta})
    if "error" in out or "access_token" not in out:
        print("signup failed for", r, str(out)[:200])
        sys.exit(1)
    accounts[r] = {"email": email, "password": password, "id": out["user"]["id"], "token": out["access_token"]}
    print(r, accounts[r]["id"])
json.dump({"run": run, "accounts": accounts}, open(os.path.join(SCRATCH, "hosted_test_accounts.json"), "w"))
print("run", run)
