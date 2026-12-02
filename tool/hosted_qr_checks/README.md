# Hosted QR checks: real sessions with disposable fictional accounts

Used on 2 Dec 2026 against the **development** project after migration 35 (checklist Q). Nothing here uses an administrator account, the owner's account or a service key: only the public sign-up and sign-in endpoints and the publishable key from the git-ignored `env/supabase.json`. The disposable accounts' passwords live in `env/hosted_test_accounts.json` (git-ignored); the scripts never print passwords, tokens or QR text.

| File | What it does |
|---|---|
| `signup_accounts.py` | Creates eight disposable accounts (`qvhost-<run>-<role>@example.test`: owner, staff, otherstaff, teacher, teacher2, studenta, studentb, studentc). None is an administrator |
| `real_session_checks.py main` | 51 checks through the same REST endpoints the apps use: tickets, who may scan, wrong center / branch / lecture, the two-step confirmation and every bypass attempt, replay, teachers read-only, duplicate scans and receipts under concurrency, seats, audit log, direct writes, expired confirmation. `access <label>` and `restored` are run around a revoked grant or a suspension; `student_suspended` checks a suspended student |
| `replay_check.py` | One QR text through preview, confirm and replay |
| `live_sync.mjs <accounts file>` | Real Realtime subscriptions (student, teacher, center) hearing one check-in |

## Fixture (run once, through the SQL editor or the connector)

Synthetic, `is_demo`, **draft** (invisible in the catalog), ids prefixed `rh-`. Replace the six placeholders with the ids that `signup_accounts.py` printed and set the lecture times to about 20 minutes from now (Cairo); the checks read the lecture start from the `START` constant at the top of `real_session_checks.py` and the booking ids from `A_P1`, `B_P1`, `B_P2`, `C_P3`.

```sql
-- centers rh-c (branches rh-c-1 "Branch One", rh-c-2 "Branch Two") and rh-c2 (branch rh-c2-1);
-- teachers rh-t (affiliated with rh-c) and rh-t2 (rh-c2);
-- grants: owner = center_owner rh-c, staff = center_staff rh-c, otherstaff = center_staff rh-c2,
--         teacher = teacher rh-t, teacher2 = teacher rh-t2;
-- offerings rh-g1 (rh-c-1), rh-g2 (rh-c-2), rh-g3 (rh-c2-1), all draft, with offering_grades,
--   group_booking_settings (enabled, no registration required);
-- periods rh-p1 (month, 1000.00 on rh-g1), rh-p2 (lecture, 200.00 on rh-g2), rh-p3 (month, 900.00 on rh-g3);
-- one session each today at <start>-<end> (rh-p1 also tomorrow 12:00);
-- confirmed bookings: studenta -> rh-p1, studentb -> rh-p1 and rh-p2, studentc -> rh-p3.
```

The setup has the same shape as the first block of `supabase/tests/qr_verification_test.sql` (centers, branches, teachers, grants, offerings, periods, sessions, bookings); results are in `docs/decisions/qr-tickets-and-attendance.md` §13.

## Revoked and suspended access

Between runs of `real_session_checks.py access <label>`: `update public.role_grants set status = 'revoked' where account_id in (<staff>, <teacher>)` then back to `'active'`; or `insert into public.account_suspensions (account_id, reason) values (...)` then `update ... set lifted_at = now()`.

## Cleanup

Nothing was deleted. The eight accounts and the `rh-` fixture rows remain on the development project (draft, demo, no public visibility). Deleting accounts needs the owner's approval; the accounts can delete themselves through the app's Delete account function, and the fixture rows can be removed with a reviewed script on request.
