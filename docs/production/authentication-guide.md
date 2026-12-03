# Production authentication guide

How accounts work in production, what you configure in Supabase, and how the first platform owner is created **without a default password, a hard-coded address or any way around two-step verification**.

## 1. How accounts work (all four applications)

* An **account is a person**, not a student (migration 28). `account_profiles` holds name and mobile for everyone. A **student profile** exists only for students (WhatsApp required). Only an active student profile can register or book. Teachers, center owners and staff, and administrators never need a student profile.
* **Roles come only from `role_grants`**, written by server functions after an invitation is accepted or by an administrator. Sign-up metadata is never used for authorization (it is copied, then cleared). Selecting "parent" grants nothing.
* **Student app:** sign up (name, mobile/WhatsApp, e-mail, password, study details) → confirmation e-mail → sign in. Password reset by e-mail. Delete account inside the app. Sessions live in the platform's secure store (Android Keystore, iOS Keychain).
* **Dashboards:** **Activate your account** with an invitation code (single use, 7 days, shown once to the inviter): create a new account or use an existing one, confirm the e-mail, sign in, enter the code. Center owners invite staff; administrators invite center owners, teachers and other administrators.
* **Administrators** must have **two-step verification (aal2)** before any administrator function answers; there is no administrator bypass of center or teacher checks. Administrator invitations give the *staff* level; only a platform owner can create an owner.
* **Suspension** bans the account in Auth, revokes sessions, and makes every role ignored; a suspended account's old token reads and changes nothing (migration 24, verified with real sessions).
* **Test domains cannot register in production** (migration 36).

## 2. What you set in the production Supabase project (Authentication)

| Setting | Value | Why |
|---|---|---|
| Confirm e-mail | **On** | Off on development only |
| SMTP | Resend, your domain, a no-reply sender and a support reply-to | Built-in sender is rate limited and for tests |
| Site URL | The student app's link (once App Links exist) or the center dashboard's HTTPS address | Used in e-mails |
| Redirect URLs (allow-list) | Only: the app's verified link and custom scheme `thanawia://auth-callback`, and the three dashboards' exact HTTPS origins | Anything else is refused; remove every localhost entry in production |
| CAPTCHA | **Off for the pilot start** (finding 83: the dashboards cannot send a Turnstile token, so enabling it would lock them out). Revisit when Turnstile is added to the dashboards | Sign-up abuse is limited by e-mail confirmation and the rate limits |
| Minimum password length | 10 or more | |
| Leaked-password protection | On if your plan allows it | The development advisor lists it as off |
| Access-token lifetime | 1 hour (default) or shorter | Window for a stolen token |
| Refresh-token reuse detection | On | |
| Rate limits | Defaults, then tighten sign-in and e-mail limits | The invitation function already limits attempts |
| Multi-factor (TOTP) | **Enabled** | Needed for administrators |
| E-mail templates | The templates in `supabase/email-templates/` | Reviewed text |

E-mail confirmation, SMTP and the redirect list are **blockers** until done and tested end to end with a real mailbox (`docs/release/production-readiness.md` items 5, 6, 8, 10).

## 3. Creating the first platform owner

There is **no default administrator and no seeded credential**. The platform has no administrator until you create yourself:

1. Preconditions: migrations 1 to 36 applied, `01_mark_production.sql` run, e-mail confirmation and SMTP working.
2. **You** create your own account with **your own real mailbox and a password only you know**. Either sign up through any Thanawia app and confirm the e-mail, or in the Supabase dashboard (Authentication, Users, Add user; tick "Auto confirm" only for this one account because you have just proven control of the mailbox by being logged in as the project owner). Never use a shared mailbox or a student account.
3. In the SQL editor run `supabase/production/03_first_platform_owner.sql` after replacing the placeholder with your address. It requires a **confirmed, non-test** address and does nothing if any administrator already exists. It writes an audit entry.
4. Open the Admin Dashboard and sign in. It asks you to **enroll an authenticator app (TOTP)** before it shows anything. Enroll a **second factor** on another device immediately and store the recovery details outside the phone.
5. From the Admin Dashboard (Permissions), invite a **second platform owner** (a person you trust) and have them do steps 2 to 4 for their own account. Two owners means one lost device does not lock the platform.

### Losing the authenticator

There is **no bypass**. If every factor is lost: another owner revokes the grant; identity is checked outside the system; the Supabase project owner removes the factors in the Supabase dashboard; the person enrolls again (security review finding 41). This is why two owners and a second factor are required.

## 4. Who may do what (summary)

| Role | Comes from | Can |
|---|---|---|
| Student | an active student profile | Browse, register, book, tickets, own history, delete account |
| Center staff / owner | `role_grants` for **one** center | Decide registrations and bookings, check-in, cash receipts, classes, team. Owners also invite staff |
| Teacher | `role_grants` linked to a teacher record | Read-only: own classes, schedule, confirmed students' names, attendance. **Cannot mark attendance or see payments** |
| Administrator (staff) | `role_grants`, aal2 | Monitor, verify and suspend centers and teachers, catalog, audit log, invitations. **Cannot** act as a center or teacher |
| Platform owner | `role_grants` owner level, aal2 | Also: administrators, agreements |

## 5. Checks before the first real user

1. Sign up with a **real** mailbox: confirmation arrives, sign-in works, password reset works, delete account works.
2. Sign up with a test domain: **refused** (migration 36).
3. Invitation: a center owner, a teacher and an administrator each activate with a code on a second real mailbox; an expired and a reused code are refused.
4. An administrator without two-step verification sees "two-step verification required" and nothing else.
5. Suspend a real test center account: it loses access immediately; lift it.
6. A development account cannot sign in to production (different project: verified by trying).
