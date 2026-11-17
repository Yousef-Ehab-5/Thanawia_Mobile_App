# ADR-002: Time zone strategy

| | |
|---|---|
| Status | **Accepted** (owner decision 6, Step 6 review, 17 Nov 2026) |
| Scope | The app (now) and the Supabase backend (Phase 7) |
| Related | PRD §3 (times in Africa/Cairo), FR-3 (expired slots hidden), ADR-001 (injected clock) |

## Context

Classes, schedules and verification dates in Thanawia are all about Cairo: a class "Sunday 6:00–8:00 PM" means 6 PM in Cairo, and a slot that ends on 30 Nov stops applying when 30 Nov ends in Cairo. The phone's own time zone can't be trusted for this: it may be set wrongly, the student may be travelling, and tests run on machines in any time zone.

## Decision

1. **Cairo time is the only civil time.** Every "today" decision (which schedule slots are current, which have expired) uses the **calendar date in Africa/Cairo**, never the device's time zone.
2. **Stored values:**

   | Value | Meaning | App type | Database type (Phase 7) |
   |---|---|---|---|
   | Class start / end | Cairo wall-clock time | `ClockTime` | `time` (no time zone) |
   | Slot valid from / until, verification dates | Cairo calendar dates | `CalendarDate` | `date` |
   | Moments (created, updated, verified-at timestamps) | Instants | `DateTime` in UTC | `timestamptz` |

   Class times are shown exactly as stored ("6:00–8:00 PM"), never converted to the device's zone.
3. **In the app:** the injected `Clock` returns an instant in UTC. `lib/core/cairo_time.dart` converts it to Cairo time using Egypt's current rules: UTC+2, and UTC+3 from the last Friday of April to the last Thursday of October, as in the IANA time zone database since 2023. `Clock.today()` returns the Cairo date. Tests use a `FixedClock` with UTC instants and cover the summer-time changes and midnight in Cairo.
4. **From Phase 7, the server is authoritative.** The Supabase queries decide which slots are current with `(now() at time zone 'Africa/Cairo')::date`, using PostgreSQL's IANA time zone database, which updates when Egypt changes its rules. The app's own conversion is then used only for demo data and for filtering results saved on the device while offline.
5. **No time zone package for now.** The rules are about 30 lines of tested code. If Egypt changes its rules, `cairo_time.dart` and its tests are updated in one place. A package such as `timezone` would be proposed through the dependency process (CLAUDE.md, rule 5) only if more zones or historical accuracy become necessary.

## Consequences

- Results don't depend on the phone's time zone setting, and tests are deterministic.
- Risk: a sudden change to Egypt's summer-time rules would make offline and demo filtering wrong by up to one hour around midnight until the app is updated. Production results are unaffected once the server decides (Phase 7).
