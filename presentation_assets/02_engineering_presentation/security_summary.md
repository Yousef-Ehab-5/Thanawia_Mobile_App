# Security summary

Evidence: hosted development schema (read-only, 9 Dec 2026), supabase/migrations, lib/data/auth, docs/decisions/accounts-security-review.md. This describes mechanisms found in the development project. **It is not a claim that the system is secure or production-ready.**

## Verified mechanisms
1. **Client:** only the publishable key ships in apps (config from git-ignored files); no service-role key in any app; sessions in flutter_secure_storage; views never touch the database (architecture rule, ADR-001).
2. **Identity:** Supabase Auth, JWT per request, PKCE email links, the implicit token flow refused, same neutral answers for existing or unknown emails, administrators need a second factor (aal2) per the admin gate (migrations 16 to 20).
3. **API exposure:** anon may read public catalog tables; for bookings, registrations, payment_records, attendance_records and student_profiles the authenticated role has SELECT only. 16 of 351 functions are executable by anon, 192 by authenticated.
4. **Row Level Security:** enabled on 59 of 59 tables, 69 policies. Students read their own rows (`auth.uid()` and `is_active_account()`); center members read their center's rows; a restrictive policy hides `is_demo` rows when the request carries the real-catalog header.
5. **Server-side rules:** 312 SECURITY DEFINER functions with `search_path` fixed to empty make status changes. Triggers refuse unauthorized real bookings and registrations, suspended accounts, non-students, and demo rows in a production database.
6. **Integrity and audit:** 110 foreign keys, CHECK constraints on statuses, unique idempotency keys, append-only lifecycle_events, audit_log and attendance_events.

## Roles
student (own data), teacher (own classes, minimum fields of confirmed students, no payments), center owner and staff (one center), administrator (approvals, audit, settings; no bypass of center or teacher checks). Roles come only from `role_grants` created through invitations.

## Observations and limits
- This is a **development** project. No production project exists; a production security review, email confirmation, CAPTCHA and verified app links are release items.
- `platform_flags.real_bookings_enabled` read **true** on the development project on 9 Dec 2026 (changed 16:41 UTC); project notes still say the switch is off. One class has a booking authorization; no center has an annual registration authorization.
- Dashboard browser-session handling and the physical-camera check-in test were not reviewed here.
- No advisor run, penetration test or hosted write test was performed for this package.
