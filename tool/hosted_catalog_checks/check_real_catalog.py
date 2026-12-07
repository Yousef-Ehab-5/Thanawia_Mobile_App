"""Hosted DEVELOPMENT project: real-catalog isolation and geography, through the
same REST endpoints the applications use (3 to 7 Dec 2026).

Uses only the publishable key from the git-ignored env/supabase.json and the
disposable test accounts of env/hosted_test_accounts.json (tool/hosted_qr_checks).
Never an administrator, the owner's account or a secret key. It writes nothing:
every write it attempts is expected to be refused. Includes the registration gate of migration 39
(do not run it against a project where that migration is missing: the
submission would then be stored). Passwords and tokens are never
printed.

    python tool/hosted_catalog_checks/check_real_catalog.py
"""

import json
import os
import sys
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
cfg = json.load(open(os.path.join(ROOT, "env", "supabase.json"), encoding="utf-8"))
accounts = json.load(
    open(os.path.join(ROOT, "env", "hosted_test_accounts.json"), encoding="utf-8")
)["accounts"]
URL = cfg["SUPABASE_URL"]
KEY = cfg["SUPABASE_PUBLISHABLE_KEY"]

results = []


def check(name, passed, detail=""):
    results.append(passed)
    print(("PASS " if passed else "FAIL ") + name + (f"  [{detail}]" if detail else ""))


def http(method, path, token=None, body=None, real=False, catalog=None):
    req = urllib.request.Request(URL + path, method=method)
    req.add_header("apikey", KEY)
    if token:
        req.add_header("Authorization", "Bearer " + token)
    if real:
        req.add_header("x-thanawia-catalog", "real")
    if catalog is not None:
        req.add_header("x-thanawia-catalog", catalog)
    data = None
    if body is not None:
        req.add_header("Content-Type", "application/json")
        data = json.dumps(body).encode()
    try:
        with urllib.request.urlopen(req, data, timeout=40) as r:
            raw = r.read()
            return r.status, (json.loads(raw) if raw else None)
    except urllib.error.HTTPError as e:
        raw = e.read()
        try:
            return e.code, json.loads(raw)
        except ValueError:
            return e.code, None


def rows(path, **kw):
    status, body = http("GET", "/rest/v1/" + path, **kw)
    if status != 200:
        raise SystemExit(f"read failed {path}: {status} {body}")
    return body


def login(role):
    status, body = http(
        "POST",
        "/auth/v1/token?grant_type=password",
        body={"email": accounts[role]["email"], "password": accounts[role]["password"]},
    )
    if status != 200:
        return None
    return body["access_token"]


def catalog_counts(**kw):
    out = {}
    for table in ("centers", "branches", "teachers", "offerings"):
        r = rows(f"{table}?select=id,is_demo", **kw)
        out[table] = (len(r), sum(1 for x in r if x["is_demo"]))
    for table in ("schedule_slots", "offering_grades", "teacher_center_affiliations",
                  "booking_periods", "group_booking_settings"):
        out[table] = len(rows(f"{table}?select=*", **kw))
    return out


print("== anonymous visitor")
plain = catalog_counts()
real = catalog_counts(real=True)
print("   without header:", plain)
print("   real header:   ", real)
check("without the header the fictional records are still readable (fixtures)",
      all(plain[t][1] > 0 for t in ("centers", "teachers", "offerings")))
check("real mode: no fictional center, branch, teacher or class",
      all(real[t][1] == 0 for t in ("centers", "branches", "teachers", "offerings")))
check("real mode keeps every real published record",
      all(real[t][0] == plain[t][0] - plain[t][1] for t in ("centers", "branches", "teachers", "offerings")),
      str({t: real[t][0] for t in ("centers", "branches", "teachers", "offerings")}))
check("child rows follow their parent in real mode",
      real["schedule_slots"] <= plain["schedule_slots"] and real["offering_grades"] <= plain["offering_grades"],
      f"slots {plain['schedule_slots']} -> {real['schedule_slots']}, grades {plain['offering_grades']} -> {real['offering_grades']}")
odd = catalog_counts(catalog="everything")
check("an unknown header value behaves like no header", odd == plain)

names = {r["name"] for r in rows("centers?select=name", real=True)}
tnames = {r["name"] for r in rows("teachers?select=name", real=True)}
print("   real centers:", sorted(names), " real teachers:", sorted(tnames))

print("== geography, public reading")
areas = rows("areas?select=id,name,name_ar,governorate,governorate_id,active&order=sort_order", real=True)
check("areas carry governorate, Arabic name and active flag",
      all(a["governorate_id"] and a["name_ar"] for a in areas if a["id"] in ("shoubra", "ain-shams", "shoubra-el-kheima")),
      ", ".join(a["id"] for a in areas))
govs = rows("governorates?select=id,name,name_ar,country_id")
check("governorates and the country are readable",
      len(govs) >= 2 and rows("countries?select=id")[0]["id"] == "egypt", ", ".join(g["id"] for g in govs))
status, _ = http("POST", "/rest/v1/areas", body={"id": "zz-probe", "name": "Probe", "governorate_id": "cairo", "sort_order": 999})
check("an anonymous visitor cannot add an area", status in (401, 403), str(status))
status, _ = http("POST", "/rest/v1/rpc/admin_geography", body={})
check("an anonymous visitor cannot call admin_geography", status in (401, 403, 404), str(status))

print("== education reference lists, as the student app reads them")
lists = {t: rows(f"{t}?select=*", real=True)
         for t in ("education_systems", "grades", "academic_tracks", "track_options", "subjects")}
check("a visitor reads systems, grades, tracks, options and subjects",
      all(lists.values()), str({t: len(v) for t, v in lists.items()}))
check("every item says whether it is offered",
      all("active" in row for v in lists.values() for row in v))
system_of = {t["id"]: t["system_id"] for t in lists["academic_tracks"]}
check("every grade-to-track row links a track of its own system",
      all(system_of.get(o["track_id"]) == o["system_id"] for o in lists["track_options"]))
status, _ = http("POST", "/rest/v1/grades", body={"id": "zz-probe", "name": "Probe", "level": 99})
check("an anonymous visitor cannot add a grade", status in (401, 403), str(status))

print("== signed-in disposable accounts")
tokens = {role: login(role) for role in accounts}
check("all eight disposable accounts still sign in", all(tokens.values()),
      ", ".join(r for r, t in tokens.items() if not t) or "8 of 8")

student = tokens.get("studenta")
if student:
    mine = rows("bookings?select=id,is_demo,status", token=student)
    mine_real = rows("bookings?select=id,is_demo,status", token=student, real=True)
    check("a student's fictional bookings are hidden in real mode only",
          len(mine) >= 1 and len(mine_real) == 0, f"fixtures {len(mine)}, real {len(mine_real)}")
    profile = rows("student_profiles?select=id,area_id", token=student, real=True)
    check("the student's own profile and area are unchanged and visible in real mode",
          len(profile) == 1 and profile[0]["area_id"] == "shoubra", str([p["area_id"] for p in profile]))
    status, body = http("POST", "/rest/v1/rpc/admin_geography", token=student, body={})
    check("a student gets nothing from admin_geography", status == 200 and body.get("reason") == "not_found", str(body)[:60])
    status, body = http("POST", "/rest/v1/rpc/admin_save_area", token=student,
                        body={"p_id": None, "p_data": {"name": "Probe", "governorate_id": "cairo"}})
    check("a student cannot add an area", status == 200 and body.get("reason") == "not_found", str(body)[:60])
    status, _ = http("PATCH", "/rest/v1/areas?id=eq.shoubra", token=student, body={"name": "Changed"})
    check("a student cannot edit an area directly", status in (401, 403), str(status))

print("== real annual registration is closed (migration 39)")
real_ids = [r["id"] for r in rows("centers?select=id&is_demo=eq.false")]
demo_policies = rows("registration_policies?select=center_id")
check("a visitor is offered no registration at a real center, and demo offers remain",
      not any(p["center_id"] in real_ids for p in demo_policies) and len(demo_policies) >= 1,
      f"{len(demo_policies)} policies visible, none of {len(real_ids)} real center(s)")
if student:
    for center_id in real_ids:
        offered = rows(f"registration_policies?select=center_id&center_id=eq.{center_id}", token=student, real=True)
        check("a student is offered no registration at the real center", offered == [], str(len(offered)))
        before = rows(f"registrations?select=id&center_id=eq.{center_id}", token=student)
        # Expected to be refused; the same call was first proven refused inside
        # a rolled-back transaction, so a regression cannot be introduced here.
        status, body = http("POST", "/rest/v1/rpc/submit_registration", token=student, real=True, body={
            "p_center_id": center_id,
            "p_form": {"student_name": "Gate check", "grade_id": "secondary-3", "area_id": "shoubra",
                       "guardian_name": "Gate check", "guardian_phone": "01000000000"},
            "p_consent_text_version": "consent-v1",
            "p_idempotency_key": "gate-check-" + center_id[:8],
        })
        refused = (status >= 400 and (body or {}).get("code") == "23514") or (
            status == 200 and (body or {}).get("outcome") == "refused")
        after = rows(f"registrations?select=id&center_id=eq.{center_id}", token=student)
        check("a direct submission to the real center is refused and stores nothing",
              refused and len(before) == 0 and len(after) == 0,
              f"{status} {str(body)[:90]}")

owner = tokens.get("owner")
if owner:
    grants = rows("role_grants?select=role,status,center_id", token=owner)
    check("the test center owner keeps its grant", any(g["role"] == "center_owner" and g["status"] == "active" for g in grants),
          str(grants))
    seen = rows("centers?select=id,is_demo&id=eq.rh-c", token=owner)
    seen_real = rows("centers?select=id,is_demo&id=eq.rh-c", token=owner, real=True)
    check("a fictional center's own staff see it in fixtures, not in real mode",
          len(seen) == 1 and len(seen_real) == 0, f"fixtures {len(seen)}, real {len(seen_real)}")

teacher = tokens.get("teacher")
if teacher:
    grants = rows("role_grants?select=role,status,teacher_id", token=teacher)
    check("the test teacher keeps its grant", any(g["role"] == "teacher" and g["status"] == "active" for g in grants))

status, body = http("POST", "/rest/v1/rpc/admin_overview", token=tokens.get("staff"), body={})
check("center staff get nothing from the administrator overview",
      status == 200 and body.get("reason") == "not_found", str(body)[:60])

print(f"\n{sum(results)} of {len(results)} checks passed")
sys.exit(0 if all(results) else 1)
