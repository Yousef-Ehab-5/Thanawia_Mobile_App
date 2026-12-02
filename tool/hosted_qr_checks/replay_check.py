import os
import importlib.util
import sys

spec = importlib.util.spec_from_file_location("hc", os.path.join(os.path.dirname(os.path.abspath(__file__)), "real_session_checks.py"))
hc = importlib.util.module_from_spec(spec)
sys.argv = ["x", "none"]
spec.loader.exec_module(hc)

hc.results.clear()
s, t = hc.my_ticket("studentb", hc.B_P2)
tok = t["token"]
pv = hc.scan("staff", "rh-c", tok, None, "rh-p2", hc.TODAY, hc.START)
name = (pv.get("detail") or {}).get("student_name")
hc.check("preview shows who it is and what it would record (present), with a confirmation token",
         pv.get("outcome") == "ready" and pv.get("status") == "present" and pv.get("confirm") and name == "Qv STUDENTB", str((name, pv.get("outcome"), pv.get("status"))))
r = hc.scan("staff", "rh-c", tok, pv["confirm"], "rh-p2", hc.TODAY, hc.START)
hc.check("the confirmation records the check-in", r.get("outcome") == "checked_in" and r.get("status") == "present", str(r)[:80])
r = hc.scan("staff", "rh-c", tok, pv["confirm"], "rh-p2", hc.TODAY, hc.START)
hc.check("replaying the same QR text with the same confirmation is a duplicate, not a second record", r.get("outcome") == "already_checked_in", str(r)[:80])
r = hc.scan("staff", "rh-c", tok, None, "rh-p2", hc.TODAY, hc.START)
hc.check("scanning it again without a confirmation also says already checked in", r.get("outcome") == "already_checked_in", str(r)[:80])
rows = hc.table("studentb", "attendance_records?select=id&booking_id=eq." + hc.B_P2)[1]
hc.check("exactly one attendance record exists for that lecture", len(rows) == 1, str(rows))
print(sum(1 for _, ok in hc.results if ok), "/", len(hc.results))
