"""Real-session security and workflow checks against the hosted DEVELOPMENT
project, with disposable fictional accounts (no administrator, no personal
account). Uses only the publishable key and the accounts' own sessions.
Usage: hosted_checks.py main | access <label>
Prints pass/fail lines; never prints tokens, passwords or QR text."""
import concurrent.futures as cf
import datetime as dt
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SCRATCH = os.path.join(ROOT, "env")
cfg = json.load(open(os.path.join(ROOT, "env", "supabase.json")))
URL, KEY = cfg["SUPABASE_URL"], cfg["SUPABASE_PUBLISHABLE_KEY"]
acc = json.load(open(os.path.join(SCRATCH, "hosted_test_accounts.json")))["accounts"]

A_P1 = "866a4875-27a1-43c9-958f-06d29943b9d3"
B_P1 = "e30be1f3-eb31-4400-815a-7a869349c62f"
B_P2 = "be69c637-7ab3-4347-858f-68bff1179eef"
C_P3 = "54bd90c4-b581-4480-ba31-51ea087a9441"
TODAY = (dt.datetime.now(dt.timezone.utc) + dt.timedelta(hours=2)).date().isoformat()  # Cairo, December
START = "15:31"
results = []


def http(method, path, token=None, body=None):
    headers = {"apikey": KEY, "Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(URL + path, data=data, method=method, headers=headers)
    try:
        r = urllib.request.urlopen(req, timeout=40)
        raw = r.read().decode()
        return r.status, (json.loads(raw) if raw else None)
    except urllib.error.HTTPError as e:
        raw = e.read().decode()
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, {"raw": raw[:120]}


def login(role):
    s, j = http("POST", "/auth/v1/token?grant_type=password", None,
                {"email": acc[role]["email"], "password": acc[role]["password"]})
    assert s == 200, (role, s)
    return j["access_token"]


tokens = {}


def tk(role):
    if role not in tokens:
        tokens[role] = login(role)
    return tokens[role]


def rpc(role, fn, params):
    return http("POST", "/rest/v1/rpc/" + fn, tk(role) if role else None, params)


def table(role, path):
    return http("GET", "/rest/v1/" + path, tk(role) if role else None)


def check(name, ok, detail=""):
    results.append((name, ok))
    print(("PASS " if ok else "FAIL ") + name + (("  [" + detail + "]") if detail and not ok else ""))


def denied(s, j):
    return s in (401, 403) or (isinstance(j, dict) and j.get("code") in ("42501", "PGRST202"))


SYMBOLIC = {"@A": ("studenta", A_P1), "@B1": ("studentb", B_P1), "@B2": ("studentb", B_P2), "@C": ("studentc", C_P3)}


def fresh(token):
    if token in SYMBOLIC:
        who, booking = SYMBOLIC[token]
        return my_ticket(who, booking)[1].get("token") or ""
    return token


def scan(role, center, token, confirm=None, period=None, date=None, start=None):
    token = fresh(token)
    return rpc(role, "center_scan_ticket", {"p_center_id": center, "p_token": token, "p_confirm": confirm,
                                            "p_period_id": period, "p_date": date, "p_start": start})[1]


def code_call(role, center, period, code, confirm=None):
    return rpc(role, "center_verify_ticket_code", {"p_center_id": center, "p_period_id": period, "p_date": TODAY,
                                                   "p_start": START, "p_code": code, "p_confirm": confirm})[1]


def my_ticket(role, booking):
    return rpc(role, "my_ticket", {"p_booking_id": booking, "p_date": TODAY, "p_start": START})


def group(period_id):
    s, j = http("POST", "/rest/v1/rpc/group_availability", None, {"p_offering_id": period_id})
    return j


def main():
    # ---- the student's ticket
    s, tA = my_ticket("studenta", A_P1)
    check("student A gets an open ticket with a token and a typed code",
          s == 200 and tA.get("state") == "open" and tA.get("token") and re.fullmatch(r"[A-Z2-9]{4}-[A-Z2-9]{4}", tA.get("code", "")))
    tokA_real = tA["token"]
    tokA = "@A"
    check("the QR text has no personal data (only references and a signature)",
          re.fullmatch(r"TQ1\.[0-9a-f]{32}\.[0-9]{8}\.1531\.[0-9]+\.[A-Za-z0-9_-]{22}", tokA_real) is not None
          and acc["studenta"]["id"].replace("-", "") not in tokA_real and "@" not in tokA_real)
    tokB, tokB2, tokC = "@B1", "@B2", "@C"
    s, j = my_ticket("studentb", A_P1)
    check("a student cannot read another student's ticket", j.get("reason") == "not_found")
    s, j = http("POST", "/rest/v1/rpc/my_ticket", None, {"p_booking_id": A_P1, "p_date": TODAY, "p_start": START})
    check("a visitor (no session) cannot call my_ticket", denied(s, j), str((s, j))[:100])
    check("a student cannot call the token or code makers or read the secret or the scan log",
          all(denied(*rpc("studenta", fn, p)) for fn, p in [
              ("ticket_token", {"p_booking": A_P1, "p_date": TODAY, "p_start": START}),
              ("ticket_code", {"p_booking": A_P1, "p_date": TODAY, "p_start": START, "p_window": 1}),
              ("ticket_confirm_token", {"p_actor": acc["studenta"]["id"], "p_method": "qr", "p_booking": A_P1, "p_date": TODAY, "p_start": START})])
          and denied(*table("studenta", "ticket_keys?select=*")) and denied(*table("studenta", "ticket_scans?select=*")))
    check("a student sees no attendance records yet", table("studenta", "attendance_records?select=id")[1] == [])

    # ---- who may scan (previews only; nothing is recorded)
    check("a student cannot scan", scan("studenta", "rh-c", tokA).get("reason") == "not_found")
    check("a teacher cannot scan", scan("teacher", "rh-c", tokA).get("reason") == "not_found")
    check("staff of another center cannot scan here", scan("otherstaff", "rh-c", tokA).get("reason") == "not_found")
    j = scan("otherstaff", "rh-c2", tokA)
    check("another center's staff scanning our ticket for their own center: wrong_center, no student detail",
          j.get("reason") == "wrong_center" and "detail" not in j)
    check("a visitor cannot scan", denied(*http("POST", "/rest/v1/rpc/center_scan_ticket", None, {"p_center_id": "rh-c", "p_token": tokA})))

    # ---- wrong center, branch, lecture (the scanner is open on rh-p1 at this hour)
    j = scan("staff", "rh-c", tokC, None, "rh-p1", TODAY, START)
    check("a ticket of another center is wrong_center (no detail)", j.get("reason") == "wrong_center" and "detail" not in j)
    j = scan("staff", "rh-c", tokB2, None, "rh-p1", TODAY, START)
    check("a ticket of another BRANCH at the same hour is wrong_lecture and names Branch Two",
          j.get("reason") == "wrong_lecture" and (j.get("detail") or {}).get("branch_name") == "Branch Two")
    j = scan("staff", "rh-c", tokA, None, "rh-p1", TODAY, "12:00")
    check("a ticket for another time than the open lecture is wrong_lecture", j.get("reason") == "wrong_lecture")

    # ---- two-step confirmation
    pv = scan("staff", "rh-c", tokA, None, "rh-p1", TODAY, START)
    confA = pv.get("confirm")
    check("a scan without a confirmation only previews (ready, a confirmation token, who and what)",
          pv.get("outcome") == "ready" and confA and (pv.get("detail") or {}).get("student_name") == "Qv HOST STUDENTA"
          and pv.get("status") == "present", str(pv)[:120])
    check("nothing was recorded by the preview",
          table("studenta", "attendance_records?select=id")[1] == [] and table("staff", "attendance_records?select=id")[1] == [])
    pvB = scan("staff", "rh-c", tokB, None, "rh-p1", TODAY, START)
    confB = pvB.get("confirm")
    # a preview by the other center's staff of the other center's ticket, to be confirmed 2 minutes later
    pvC = scan("otherstaff", "rh-c2", "@C", None, "rh-p3", TODAY, START)
    confC = pvC.get("confirm")
    t_preview_c = time.time()
    check("the other center's staff previews their own ticket (ready)", pvC.get("outcome") == "ready" and confC, str(pvC)[:80])
    pvO = scan("owner", "rh-c", tokA, None, "rh-p1", TODAY, START)
    confOwnerA = pvO.get("confirm")
    bad = []
    for label, c in [("garbage", "garbage"), ("empty", ""), ("forged expiry", "999999999999." + "A" * 22),
                     ("another ticket's confirmation", confB), ("another staff member's confirmation", confOwnerA),
                     ("altered signature", confA[:-1] + ("B" if confA[-1] == "A" else "A")),
                     ("altered expiry", confA.split(".")[0] + "0." + confA.split(".")[1])]:
        r = scan("staff", "rh-c", tokA, c, "rh-p1", TODAY, START)
        if r.get("reason") != "confirmation_invalid":
            bad.append((label, str(r)[:60]))
    check("garbage, empty, forged, foreign, altered confirmations are refused (confirmation_invalid)", not bad, str(bad))
    r = code_call("staff", "rh-c", "rh-p1", my_ticket("studenta", A_P1)[1].get("code") or tA["code"], confA)
    check("a QR confirmation cannot confirm a typed code", r.get("reason") == "confirmation_invalid", str(r)[:80])
    check("none of the bypass attempts recorded anything", table("staff", "attendance_records?select=id")[1] == [])
    r = scan("staff", "rh-c", tokA, confA, "rh-p1", TODAY, START)
    check("the right staff member's confirmation records the check-in (present)",
          r.get("outcome") == "checked_in" and r.get("status") == "present", str(r)[:100])
    r = scan("staff", "rh-c", tokA, confA, "rh-p1", TODAY, START)
    check("replaying the same confirmation is a duplicate, not a second record", r.get("outcome") == "already_checked_in")
    rows = table("studenta", "attendance_records?select=id,status,method")[1]
    check("the student's own attendance shows exactly one record (qr, present)",
          len(rows) == 1 and rows[0]["status"] == "present" and rows[0]["method"] == "qr", str(rows))
    s, t2 = my_ticket("studenta", A_P1)
    check("the student's ticket now says checked in and shows no QR", t2.get("state") == "checked_in" and not t2.get("token"))
    check("another student sees none of it", table("studentb", "attendance_records?select=id")[1] == [])

    # ---- teachers are read-only
    s, js = rpc("teacher", "teacher_attendance_sessions", {"p_teacher_id": "rh-t", "p_from": TODAY, "p_to": TODAY})
    row = next((x for x in js.get("rows", []) if x["period_id"] == "rh-p1"), None)
    check("the teacher sees the lecture with live counts (1 present)", row and row["present"] == 1 and row["expected"] == 2, str(js)[:100])
    s, jr = rpc("teacher", "teacher_attendance_roster", {"p_teacher_id": "rh-t", "p_period_id": "rh-p1", "p_date": TODAY, "p_start": START})
    check("the teacher's roster has names and grades and no payment data",
          jr.get("outcome") == "roster" and "payment" not in json.dumps(jr) and len(jr["rows"]) == 2)
    s, j = rpc("teacher", "teacher_set_attendance", {"p_teacher_id": "rh-t", "p_booking_id": B_P1, "p_date": TODAY, "p_start": START,
                                                       "p_status": "present", "p_reason": "Parent called"})
    check("the teacher CANNOT record attendance (permission denied)", denied(s, j) and "reason" not in (j or {}), str((s, j))[:100])
    check("the teacher cannot write the table or read it directly",
          denied(*http("POST", "/rest/v1/attendance_records", tk("teacher"), {"booking_id": B_P1}))
          and table("teacher", "attendance_records?select=id")[1] == [])
    s, j = rpc("teacher2", "teacher_attendance_sessions", {"p_teacher_id": "rh-t", "p_from": TODAY, "p_to": TODAY})
    check("another teacher cannot read this teacher's lectures", j.get("reason") == "not_found")
    s, jn = rpc("teacher", "teacher_notifications", {"p_teacher_id": "rh-t", "p_limit": 50})
    check("the teacher's notification list shows no check-in signals", "attendance_recorded" not in json.dumps(jn))
    ev = table("teacher", "teacher_events?select=kind&kind=eq.attendance_recorded")[1]
    check("but the live signal exists for the attendance page", isinstance(ev, list) and len(ev) >= 1)
    ev = table("studenta", "student_events?select=kind&kind=eq.attendance_changed")[1]
    check("and the student's live signal exists", isinstance(ev, list) and len(ev) >= 1)

    # ---- duplicates: concurrent confirmed scans and receipts
    before = group("rh-g1")
    tokB_f = my_ticket("studentb", B_P1)[1]["token"]
    pv = scan("staff", "rh-c", tokB_f, None, "rh-p1", TODAY, START)
    confB2 = pv["confirm"]
    with cf.ThreadPoolExecutor(8) as ex:
        outs = list(ex.map(lambda _: scan("staff", "rh-c", tokB_f, confB2, "rh-p1", TODAY, START), range(8)))
    n_in = sum(1 for o in outs if o.get("outcome") == "checked_in")
    n_dup = sum(1 for o in outs if o.get("outcome") == "already_checked_in")
    rowsB = table("studentb", "attendance_records?select=id&booking_id=eq." + B_P1)[1]
    check("8 simultaneous confirmed scans of one ticket: 1 check-in, 7 duplicates, 1 record",
          n_in == 1 and n_dup == 7 and len(rowsB) == 1, f"{n_in}/{n_dup}/{len(rowsB)}")
    key = "rh-cash-key-b-p1-0001"
    with cf.ThreadPoolExecutor(8) as ex:
        outs = list(ex.map(lambda _: rpc("staff", "center_record_cash_payment",
                                         {"p_center_id": "rh-c", "p_booking_id": B_P1, "p_amount_piasters": 40000,
                                          "p_note": "RH first part", "p_key": key})[1], range(8)))
    rec = table("studentb", "payment_records?select=id,amount_piasters,status&booking_id=eq." + B_P1)[1]
    check("the same cash receipt sent 8 times at once is ONE receipt of 400.00",
          len(rec) == 1 and rec[0]["amount_piasters"] == 40000 and all(o.get("outcome") == "recorded" for o in outs), str(rec))
    r = rpc("staff", "center_record_cash_payment", {"p_center_id": "rh-c", "p_booking_id": B_P1, "p_amount_piasters": 70000, "p_note": None, "p_key": "rh-cash-key-b-p1-0002"})[1]
    check("a receipt larger than what is still due (1000.00 - 400.00) is refused", r.get("reason") == "exceeds_due")
    with cf.ThreadPoolExecutor(2) as ex:
        outs = list(ex.map(lambda i: rpc("staff", "center_record_cash_payment",
                                         {"p_center_id": "rh-c", "p_booking_id": B_P2, "p_amount_piasters": 20000, "p_note": None,
                                          "p_key": f"rh-cash-key-b-p2-000{i}"})[1], range(2)))
    got = sorted(o.get("outcome") or o.get("reason") for o in outs)
    check("two simultaneous full payments of a 200.00 lecture: one recorded, one exceeds_due", got == ["exceeds_due", "recorded"], str(got))
    r = rpc("staff", "center_void_cash_payment", {"p_center_id": "rh-c", "p_payment_id": rec[0]["id"], "p_reason": "Entered in error"})[1]
    check("staff cannot cancel a receipt (owner only)", r.get("reason") == "owner_only")
    check("cash is separate from attendance: B was checked in with a balance due and paid without a second check-in",
          len(table("studentb", "attendance_records?select=id&booking_id=eq." + B_P1)[1]) == 1)
    after = group("rh-g1")
    check("seats are unchanged by check-ins and receipts (availability identical)", before == after, f"{before} / {after}")
    s, jc = rpc("staff", "center_sessions", {"p_center_id": "rh-c", "p_from": TODAY, "p_to": TODAY})
    check("the center's lecture list shows 2 present of 2", any(x["period_id"] == "rh-p1" and x["present"] == 2 and x["expected"] == 2 for x in jc.get("rows", [])), str(jc)[:140])

    # ---- manual correction audited (owner reads the audit log; staff does not)
    r = rpc("owner", "center_set_attendance", {"p_center_id": "rh-c", "p_booking_id": A_P1, "p_date": TODAY, "p_start": START,
                                              "p_status": "excused", "p_reason": "RH verification correction"})[1]
    check("the center owner corrects attendance by hand with a reason", r.get("outcome") == "saved", str(r)[:80])
    r = rpc("staff", "center_set_attendance", {"p_center_id": "rh-c", "p_booking_id": A_P1, "p_date": TODAY, "p_start": START,
                                              "p_status": "present", "p_reason": ""})[1]
    check("a correction without a reason is refused", r.get("reason") == "reason_required")
    aud = table("owner", "audit_log?select=action,reason,details&entity_id=eq." + A_P1)[1]
    check("the correction is in the audit log with its reason and the previous status",
          any(a["reason"] == "RH verification correction" and a["details"].get("from") == "present" for a in aud), str(aud)[:140])
    check("staff cannot read the audit log", table("staff", "audit_log?select=id&entity_id=eq." + A_P1)[1] == [])
    check("the student cannot read it", table("studenta", "audit_log?select=id")[1] == [])
    hist = my_tickets = rpc("studenta", "my_tickets", {"p_from": TODAY, "p_to": TODAY})[1]
    check("the student's history shows the corrected status", any(r_.get("attendance_status") == "excused" for r_ in hist.get("rows", [])))
    # restore for the expiry check below
    # ---- direct table writes are denied
    check("staff cannot write attendance or receipts directly",
          denied(*http("PATCH", "/rest/v1/attendance_records?booking_id=eq." + B_P1, tk("staff"), {"status": "absent"}))
          and denied(*http("POST", "/rest/v1/payment_records", tk("staff"), {"booking_id": B_P1, "amount_piasters": 1}))
          and denied(*http("DELETE", "/rest/v1/payment_records?booking_id=eq." + B_P1, tk("staff"), None)))

    # ---- expired confirmation (wait until 125 s after the preview of the other center's ticket)
    wait = 125 - (time.time() - t_preview_c)
    if wait > 0:
        time.sleep(wait)
    tokC2 = "@C"
    r = scan("otherstaff", "rh-c2", tokC2, confC, "rh-p3", TODAY, START)
    check("a confirmation older than 2 minutes is refused as expired (confirmation_expired)", r.get("reason") == "confirmation_expired", str(r)[:80])
    check("and nothing was recorded for that student", table("studentc", "attendance_records?select=id")[1] == [])
    r = scan("otherstaff", "rh-c2", tokC2, None, "rh-p3", TODAY, START)
    r = scan("otherstaff", "rh-c2", tokC2, r.get("confirm"), "rh-p3", TODAY, START)
    check("a fresh preview then confirmation records it (the expired one did not poison the ticket)", r.get("outcome") == "checked_in", str(r)[:80])

    passed = sum(1 for _, ok in results if ok)
    print(f"\n{passed}/{len(results)} checks passed")
    sys.exit(0 if passed == len(results) else 1)


def access(label):
    """Used while a grant is revoked or an account is suspended: staff and teacher lose access at once."""
    tokB_ = my_ticket("studentb", B_P2)[1].get("token") or ""
    bad = []
    r = scan("staff", "rh-c", tokB_, None, "rh-p1", TODAY, START)
    if r.get("reason") != "not_found":
        bad.append(("scan", str(r)[:60]))
    r = code_call("staff", "rh-c", "rh-p1", "ABCD-EFGH")
    if r.get("reason") != "not_found":
        bad.append(("code", str(r)[:60]))
    r = rpc("staff", "center_set_attendance", {"p_center_id": "rh-c", "p_booking_id": B_P1, "p_date": TODAY, "p_start": START,
                                              "p_status": "late", "p_reason": "should be refused"})[1]
    if r.get("reason") != "not_found":
        bad.append(("mark", str(r)[:60]))
    r = rpc("staff", "center_record_cash_payment", {"p_center_id": "rh-c", "p_booking_id": B_P1, "p_amount_piasters": 100, "p_note": None, "p_key": "rh-cash-key-" + label})[1]
    if r.get("reason") != "not_found":
        bad.append(("cash", str(r)[:60]))
    for fn, p in [("center_sessions", {"p_center_id": "rh-c", "p_from": TODAY, "p_to": TODAY}),
                  ("center_attendance_roster", {"p_center_id": "rh-c", "p_period_id": "rh-p1", "p_date": TODAY, "p_start": START})]:
        r = rpc("staff", fn, p)[1]
        if r.get("reason") != "not_found":
            bad.append((fn, str(r)[:60]))
    for fn, p in [("teacher_attendance_sessions", {"p_teacher_id": "rh-t", "p_from": TODAY, "p_to": TODAY}),
                  ("teacher_attendance_roster", {"p_teacher_id": "rh-t", "p_period_id": "rh-p1", "p_date": TODAY, "p_start": START})]:
        r = rpc("teacher", fn, p)[1]
        if r.get("reason") != "not_found":
            bad.append((fn, str(r)[:60]))
    check(f"[{label}] staff and teacher lose scanning, codes, marking, cash, lists and rosters at once", not bad, str(bad))
    sys.exit(0 if not bad else 1)


def restored():
    tok = my_ticket("studentb", B_P2)[1].get("token") or ""
    r = scan("staff", "rh-c", tok, None, "rh-p1", TODAY, START)
    ok = r.get("reason") in ("wrong_lecture", "invalid")  # access is back (the call reached the checks, not "not_found")
    r2 = rpc("teacher", "teacher_attendance_sessions", {"p_teacher_id": "rh-t", "p_from": TODAY, "p_to": TODAY})[1]
    check("[restored] staff and teacher have access again", ok and r2.get("outcome") == "sessions", str(r)[:60])
    sys.exit(0 if ok and r2.get("outcome") == "sessions" else 1)


def student_suspended():
    s, j = my_ticket("studenta", A_P1)
    check("[student suspended] a suspended student has no ticket", j.get("reason") == "not_found", str(j)[:60])
    sys.exit(0 if j.get("reason") == "not_found" else 1)


if __name__ == "__main__":
    {"main": main, "restored": restored, "student_suspended": student_suspended}.get(sys.argv[1], lambda: access(sys.argv[1]))()
