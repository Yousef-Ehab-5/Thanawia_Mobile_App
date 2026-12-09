"""Asks the hosted API, as an anonymous visitor, what it may and may not read.

    python supabase/checks/hosted_public_api_check.py            # after the latest migrations (to 55)

Read only: every request asks for zero rows (or only a count), so no record is
transferred or printed. Uses the publishable key from env/supabase.json, which
is never printed. Sends the student app's `x-thanawia-catalog: real` header.
"""

import json
import os
import sys
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
with open(os.path.join(ROOT, "env", "supabase.json"), encoding="utf-8") as handle:
    CONFIG = json.load(handle)
URL = CONFIG["SUPABASE_URL"].rstrip("/") + "/rest/v1/"
KEY = CONFIG["SUPABASE_PUBLISHABLE_KEY"]

HIDDEN = {
    "teachers": ["account_id", "verification_note", "verified_by", "suspension_reason", "archived_by"],
    "centers": ["verification_note", "verified_by", "suspension_reason"],
    "offerings": ["classified_by"],
    "teacher_center_affiliations": ["requested_by", "decided_by"],
    "group_booking_settings": ["agreement_reference"],
}
# Migration 51: moderation states and dates.
HIDDEN_BY_51 = {
    "teachers": ["verified_at", "suspended_at", "archived_at"],
    "centers": ["verification_status", "verified_at", "suspended_at"],
    "offerings": ["classified_at"],
    "teacher_center_affiliations": ["created_at", "decided_at"],
}
PRIVATE_TABLES = ["class_private", "class_proposals", "teacher_agreements", "class_booking_authorizations",
                  "class_booking_events", "center_registration_authorizations", "review_authorship",
                  "platform_booking_events", "class_capacity"]
# What the student app asks for.
PUBLIC = {
    "centers": "id,name,name_ar,description,cover_path,logo_path,status,is_demo",
    "teachers": "id,name,name_ar,main_subject_id,about,photo_path,status,is_demo,verification_status",
    "offerings": "id,teacher_id,branch_id,subject_id,price_piasters,price_unit,status,"
                 "offering_grades(grade_id),schedule_slots(day,start_time,end_time)",
    "class_details": "offering_id,hosting,delivery_mode,title,area_id,online_platform",
    "teacher_profile_details": "teacher_id,experience,qualifications,delivery_modes",
    "teacher_links": "id,teacher_id,kind,label,url,platform",
    "subjects": "id,name,name_ar,icon_key,active",
    "education_systems": "id,name,name_ar,active",
    "grades": "id,name,name_ar,level,active",
    "academic_tracks": "id,name,name_ar,system_id,active",
    "areas": "id,name,name_ar,governorate_id,active",
    # Migration 55: how a package is priced.
    "booking_periods": "id,offering_id,kind,price_piasters,pricing_model,session_price_piasters,academic_year_id",
}


def get(path, headers=None):
    request = urllib.request.Request(URL + path, headers={
        "apikey": KEY, "x-thanawia-catalog": "real", **(headers or {})})
    try:
        with urllib.request.urlopen(request, timeout=30) as reply:
            return reply.status, reply.headers.get("Content-Range", "")
    except urllib.error.HTTPError as error:
        return error.code, ""


def main():
    hidden = {t: list(c) for t, c in HIDDEN.items()}
    for table, columns in HIDDEN_BY_51.items():
        hidden.setdefault(table, []).extend(columns)
    results = []

    def check(ok, text):
        results.append(ok)
        print(("ok   " if ok else "FAIL ") + text)

    for table, columns in hidden.items():
        for column in columns:
            status, _ = get(f"{table}?select={column}&limit=0")
            check(status in (401, 403), f"refused: {table}.{column} (HTTP {status})")
    for table in PRIVATE_TABLES:
        status, _ = get(f"{table}?select=*&limit=0")
        check(status in (401, 403), f"refused: table {table} (HTTP {status})")
    for table, columns in PUBLIC.items():
        status, _ = get(f"{table}?select={columns}&limit=0")
        check(status == 200, f"readable: {table} (HTTP {status})")
    for table in ("centers", "teachers", "offerings"):
        status, span = get(f"{table}?select=id", {"Prefer": "count=exact", "Range": "0-0"})
        print(f"     published real {table}: {span.split('/')[-1] if '/' in span else '?'}")

    print(f"{sum(results)} of {len(results)} checks passed")
    sys.exit(0 if all(results) else 1)


if __name__ == "__main__":
    main()
