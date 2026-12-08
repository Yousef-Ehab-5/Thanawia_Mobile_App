# Teacher independence, class management and booking control (8 Dec 2026)

**State:** implemented and tested locally on branch `prototype-and-accounts`. **Hosted development has migrations 1 to 42. Migrations 43 to 48 are not applied.** Nothing was pushed, deployed or activated, and no existing record was changed.

## What was built

* **Classes:** center-hosted, private group and online, with delivery (in person, online, hybrid) separate from hosting. A teacher proposes center classes (active affiliation only); center staff decide. A verified teacher drafts independent classes; an administrator reviews them before students see them. No dummy centers or branches.
* **Booking control:** each real class is closed until a platform owner opens it (open, pause, close, reopen; reason required; history kept). The platform switch stays the master. Closing never cancels a confirmed booking.
* **Registration (migration 48):** the platform switch used to open annual registration at every eligible center too. Each real center now needs its own authorization, closed by default.
* **Teachers:** archive, restore, disconnect, and permanent deletion only when nothing depends on the record.
* **Profiles and links:** experience, qualifications and modes (optional, shown as the teacher's own words); https links approved by an administrator.
* **Student app:** redesigned teacher profile, class tabs, private groups and online classes in discovery, per-course prices, and address, join link and payment instructions for confirmed students only.
* **Dashboards:** keep the page on refresh and show an error with Retry instead of an endless splash.

## Choices you should check

1. **One place at a time.** The class tabs filter the places; the profile still shows one place's classes, so schedule, price and address always change together (the approved branch-switch rule). The tabs appear only when a teacher has more than one kind of class.
2. **No Share button:** there was no existing sharing workflow to reuse.
3. **Real center classes now also require** a published, verified, unsuspended teacher.
4. **Experience and qualifications** are now shown; this brief supersedes the earlier exclusion of experience claims.
5. **Account deletion test:** `delete_account_test.sql` now lists six more "set null" references (who archived, reviewed, proposed, decided or authorized). The record stays when that account is deleted. The test says such an exception needs your decision: please confirm.
6. **Privacy fix (migration 43):** on the hosted project today, internal columns of teachers, centers and classes (such as account ID and verification note) can be read by anyone using the public key. Migration 43 closes this.

## Limitations

* No QR ticket or attendance for independent or online classes. The app may still offer "My ticket" for such a lecture; it then says there is no ticket.
* No payment processing; payment instructions are text from the teacher.
* The teacher UI proposes new center classes only; the server also supports proposing changes to an existing class, without a screen yet.
* Independent booking periods can be added but not edited in the UI.
* Booking availability is shown by the booking section, not on each profile class card.
* Student app builds made before this change cannot read the catalog after migration 43, and would label private groups "Online".
* A browser reload loses unsaved form input; people searches are not kept in the address.
* Screenshots were rendered by widget tests with invented data, not on a device or a browser against a server. The new features have not been run against the hosted project.

## The teacher from your screenshot (read-only finding)

**Reda Elfarouk** is still in the Admin list because a login account and a marketplace profile are separate records. The login account no longer exists; the profile stayed. It is suspended and unlisted, so students do not see it. It has one class and one ended center affiliation, so it cannot be deleted permanently. **Safe action, after migration 44:** Admin Dashboard, Teachers, open the profile, **Archive the profile**, give a reason. I changed nothing.

## Applying migrations 43 to 48 (your action, only when you approve)

First use only the newly built apps and dashboards: older builds read whole rows and stop loading the catalog after migration 43. The new builds also work before the migrations.

```powershell
cd D:\Thanawia_app
npx supabase@latest login
npx supabase@latest link --project-ref aqrbdpgqtdbzohkoyzbb
npx supabase@latest db push --remote --dry-run
```

The dry run must list **exactly** these six, otherwise stop:

| Migration | Effect |
|---|---|
| `…000043_catalog_column_privacy` | Public can no longer read internal columns |
| `…000044_teacher_lifecycle` | Archive columns and administrator functions |
| `…000045_teacher_profiles_and_links` | Profile details and moderated links |
| `…000046_independent_classes` | Class details, private data, proposals; adds per-course price |
| `…000047_class_booking_authorization` | Teacher agreements; per-class opening, closed by default |
| `…000048_registration_authorization` | Per-center registration opening, closed by default |

```powershell
npx supabase@latest db push --remote
npx supabase@latest migration list --remote
```

Do not use `--include-seed` and never run `supabase config push`. Then tell me, and I will compare the schema and run read-only and rolled-back checks.

**Effects:** no existing row is changed or deleted. Every real class and every real center registration is closed afterwards. Demo records behave as before.

**Rollback:** there are no down scripts. The new tables can stay unused. Migrations 43, 47 and 48 change permissions or rules; undoing them means a new forward migration that restores the earlier grants or function bodies (undoing 43 would expose the internal columns again). Do not delete the new tables once they hold records.

## Opening booking for one real class (only after you choose it)

Needed, in this order:

1. The class is listed. Its teacher is listed, verified, not suspended or archived.
2. **Center class:** center verified, not suspended, written agreement in effect. **Independent class:** review approved, and a signed agreement recorded on the teacher (Admin, Teachers).
3. A booking period with seats; the center (Center Dashboard) or teacher (Teacher Dashboard, Booking) takes requests.
4. If the class requires annual registration, either turn that requirement off for the class, or open the center's registration (Admin, Centers, Annual registration). This lets students send their details, so decide it deliberately.
5. The platform switch, in the Supabase SQL editor, your decision only:
   `update public.platform_flags set real_bookings_enabled = true, changed_at = now(), note = '<why>' where id;`
6. Admin Dashboard, Classes, that class, **Booking**, **Open booking**, with a reason. The dialog lists anything still blocking.

Emergency stop for everything: set `real_bookings_enabled = false`. For one class: **Pause** or **Close**.

The project rules still apply: real bookings stay off until fulfilment (D1) and a written agreement exist, and this is the development project, which is not approved for real students.

## Manual acceptance (after the migrations)

1. Restart the dashboards; refresh a deep page and use back and forward.
2. Teacher: edit experience and add a link; Admin: approve it; student app: see it on the profile and open it.
3. Teacher: create an online class and a private group, submit; Admin: approve; student app: find them in Explore.
4. Teacher: propose a center class; Center: approve it.
5. Admin: open a class's Booking dialog and confirm it stays closed and says why.
6. Admin: try archive and restore on a test teacher (not a real one).
