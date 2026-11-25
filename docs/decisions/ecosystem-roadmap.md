# Thanawia ecosystem: long-term roadmap (proposal)

| | |
|---|---|
| Date | 25 Nov 2026 |
| Status | **The four interfaces are APPROVED as long-term product scope (owner, 25 Nov 2026), and `CLAUDE.md` hard rules 3 and 8 were amended accordingly** (portals, and a web target for them only, are allowed in their own phases). **The phases E0 to E3, their order and the decisions E-D1 to E-D6 are still a proposal**, and nothing in E0 to E3 is started: the student app and its backend work come first, and the portals are built one at a time, never simultaneously. Existing phase identifiers (Phases 0 to 13, B0 to B10, Gates 0 to 2, specs R1 to R6) and `docs/documents/PRD.md` stay as they are |
| Source | Owner direction, 25 Nov 2026 |
| Related | `docs/decisions/phase-b-plan.md`, `docs/decisions/auth-completion-plan.md`, `docs/decisions/accounts-security-review.md` |

## 1. The four interfaces on one backend

All four are **clients of the same Supabase backend** (one PostgreSQL database, one Auth service). None of them is trusted: **every permission is decided by the database** (Row Level Security and server functions), never by the interface.

| # | Interface | Who uses it | Relationship to current work |
|---|---|---|---|
| 1 | **Student Mobile Application** | Students (Android and iOS) | **Exists** (prototype on demo data; accounts on Supabase). Continues through Phases 5 to 13 and B1 to B10 |
| 2 | **Teacher Management Portal** | Teachers | **Future, dedicated phase E1** (§5). Today a teacher has no login: teacher data is entered by Thanawia (Phase 9, internal data workflow) |
| 3 | **Educational Center Management Portal** | Center owners and staff | **Future, phase E2.** The minimal center-staff workflow (R6, steps B6 demo and B8 real) is its first slice and is not replaced |
| 4 | **Thanawia Administration Dashboard** | Thanawia operators | **Future, phase E3.** Today administration is the restricted Supabase workflow (Phase 9, decision D4 option A); this dashboard is that plan's "option B", whose upgrade triggers include teacher or center self-service |

**Platform and technology are undecided** (decision E-D2); `CLAUDE.md` now allows a web target for the portals. The choice is an engineering decision for the start of E0 (the owner is asked only if it changes the technology stack materially). Options: (a) Flutter web, sharing domain code with the app; (b) a separate web application; (c) role-based sections inside the mobile app. Because every interface only calls the backend's tables and functions, the **backend contract below does not depend on the choice**.

## 2. Proposed phases (new identifiers; none replaces an existing one)

| ID | Phase | Depends on | Notes |
|---|---|---|---|
| **E0** | **Role and authorization foundation** (shared by all portals) | Real catalog tables (Phase 7 / B7), authentication completion phase | Role model, role-grant tables, helper functions, audit log, invitation flow, MFA policy, the RLS test matrix. No portal UI |
| **E1** | **Teacher Management Portal** (§5) | E0, B7, B8, a teacher verification process | Dedicated phase, as requested |
| **E2** | **Center Management Portal** | E0, B8 (real minimal staff workflow), a signed center agreement (RB-16) | Extends R6 |
| **E3** | **Administration Dashboard** | E0 | A minimal verification and audit slice (**E3-min**) is needed **before E1 or E2 go live**, because teacher and center onboarding must be approved by a Thanawia operator |

Order is a proposal: E0 → E3-min → E1 and E2 (in the order the pilot needs) → rest of E3. The existing approved order (Phase 5 closes → B1 to B6 demo → owner review → Phase 7 with B7 → Phase 8 → B8, B9 → Phase 9 → B10 → Phases 11 to 12) is **unchanged**; E0 starts after B7 at the earliest. No dates are given because none are known.

## 3. Authorization model (requirements for E0)

1. **One person, one account, many role grants.** Identity stays in Supabase Auth (`auth.users`). What a person may do is a set of **role grants** held in the database, not a column on the account, so the same account can be a student and a teacher, or a teacher and a center manager.
2. **Roles and scopes (proposed):**

   | Role | Scope | May |
   |---|---|---|
   | `student` | self (exists as a profile row today) | Own profile, registrations, bookings, schedule, notifications |
   | `teacher` | one teacher profile, and the groups that teacher teaches | Edit own profile; propose and manage own groups; see rosters of own groups **only at centers where an active affiliation exists** |
   | `center_staff` / `center_owner` | **one center** (representatives: named groups) | Run that center's registrations, bookings, groups, quotas; owners also invite and remove staff |
   | `thanawia_admin` (and narrower operator roles later) | platform, or a named capability | Verify teachers and centers, support, audit; **every action logged** |

   **Decided (25 Nov 2026, engineering decision under the autonomous-delivery rule): one general `role_grants` table** (migration `20261125000005_education_catalog.sql`), which is the `staff_roles` of `CLAUDE.md` hard rule 7. See `docs/decisions/education-catalog.md`.
3. **Teachers at multiple centers.** The teacher and the center are separate records joined by an **affiliation** (teacher, center, status, who approved, when). A teacher sees and edits only what belongs to an **active** affiliation, per center. The two sides own different data: the teacher owns biography and qualifications; the center owns schedule, price and seat quota for its groups. Changes that affect both need both sides' agreement (open question E-D5).
4. **Center-specific isolation.** Every center-scoped table carries the center id. Row Level Security allows a row only to members of that center. There is no query that spans centers except for Thanawia admins, and that access is audited.
5. **Server-enforced authorization.**
   - Roles are read **from the database on every request**. They are **never** taken from `user_metadata` (the user can edit it, and the existing review found it also leaks into tokens), and not trusted from a token alone, because a token goes stale after a revocation.
   - **Nobody grants themselves a role**: no role comes from sign-up, from client code or from a parameter. Grants are created by an invitation accepted by the invited person, or by an operator after verification.
   - Status changes (registration, booking, verification, affiliation) happen only through server functions that check the actor's role and scope; clients never write status columns (`CLAUDE.md` hard rule 7).
   - Every privileged function takes the **explicit scope** (for example the center id) and verifies the caller holds the role **for that scope**, so a user with several roles cannot act in the wrong context by accident.
   - The service-role key exists only on the server side (server functions); no interface contains it.
6. **Stronger sign-in for stronger roles:** multi-factor authentication required for operators and center owners, and a fresh sign-in for sensitive actions (role changes, deletions, exports).
7. **Immediate revocation:** removing a grant, a staff member or an affiliation takes effect on the next request.
8. **Audit:** one append-only log of privileged actions (who, which scope, what, when), readable only by authorized operators; contains no student personal data beyond identifiers.
9. **Account lifecycle with several roles:** deleting a student account (step S7 of the authentication plan) must not delete a teacher's or a center's records held under the same person; deletion rules per role are defined in E0 (decision A8 of the authentication plan, extended).
10. **Data protection for minors:** teachers and centers see only the student data their role needs, only for students registered or booked with them, under the written center agreement (RB-16) and an updated privacy notice (authentication plan §9); every such read path is audited. Teacher identity and credentials are verified by Thanawia before any teacher profile is shown as verified, and nothing is displayed as verified unless it is.
11. **Test matrix (E0 acceptance):** for each role and each table, an automated test of what is allowed and denied; cross-center isolation tests; privilege-escalation tests (editing own metadata, replaying or tampering with invitations, calling a function with another center's id); revocation tests; the existing overbooking and concurrency tests stay.

## 4. Decisions for the owner (new identifiers; the A1 to A9 numbering belongs to the authentication plan)

| ID | Decision | Options | Recommendation | Consequence |
|---|---|---|---|---|
| E-D1 | Role table | Keep `staff_roles` for staff only and add a teacher table; or one general `role_grants` | One general role-grants table | **DECIDED and built (25 Nov 2026): `role_grants`** |
| E-D2 | Portal technology and platform | Flutter web; a separate web app; role sections in the mobile app | Decide at E0; prefer the option that needs the fewest new platforms to secure | Needs an amendment of hard rules 3 and 8; affects hiring and hosting |
| E-D3 | Who approves a new teacher | Thanawia only; Thanawia plus the first affiliated center | Thanawia verifies identity and credentials; the center approves the affiliation | Slower onboarding, higher trust |
| E-D4 | Can a person be a student and a teacher on one account | Yes with separate scopes; no, separate accounts | Yes, with separate scopes and an explicit context switch | One login; more careful deletion and privacy rules |
| E-D5 | Who may change a group shared by a teacher and a center | Center only; either with the other's approval | Either side proposes, the other approves | An approval workflow and its notifications |
| E-D6 | Minimum operator tooling before the first teacher goes live (E3-min) | Supabase dashboard; a small admin screen | A small admin screen for verification and audit | Some effort before E1; avoids dashboard-wide database power |

## 5. Phase E1: Teacher Management Portal (dedicated future phase)

**Goal.** Let a verified teacher keep their own profile and their groups up to date at one or several centers, without Thanawia staff typing the data, while students and centers can trust it.

**Proposed scope (to be turned into specs and approved before any code, per the UI approval gates, hard rule 4):**
- **Invitation or claim and verification:** a teacher joins by invitation or by claiming a profile Thanawia created; identity and credentials are checked by an operator; nothing is shown as verified before that.
- **Own profile:** photo, biography, subjects, grades, teaching modes (center, online, private, small groups), qualifications and links, each field published only after review.
- **Affiliations:** request to teach at a center; see and end own affiliations; one view per center.
- **Groups and sessions** at affiliated centers: propose groups, set sessions and notes within what the center allows; the center confirms seats and prices.
- **Rosters and attendance** for **own groups only**, minimal student data, if the owner approves attendance tracking (it appears in the product vision but is not part of the approved V1).
- **Notifications** about requests, changes and cancellations (in-app first).

**Out of scope for E1 unless separately approved:** payments and commissions, ratings and reviews, video lessons, sample videos and LMS integration, teacher websites, discounts (all appear in the product vision and remain outside the approved scope), parent accounts.

**Prerequisites:** E0 complete; real catalog and groups on the backend (B7); the real staff workflow (B8) so a center can approve; E3-min for verification; a teacher agreement and privacy notice reviewed by a lawyer.

**Acceptance (summary):** a teacher can manage only their own profile and groups; sees only rosters of groups they teach at centers where their affiliation is active; a second center cannot see the first center's groups or students; revoking an affiliation removes access at once; every role test in §3 item 11 passes; owner approves Gate 1 specs and Gate 2 screenshots.

**Risks:** fake or impersonated teachers (mitigation: verification, invitations, audit); a teacher's access to minors' data (mitigation: scope, minimal fields, agreements, logging); disagreements between a teacher and a center about a shared group (E-D5).

## 6. What this document changes

Only the scope statement above (portals approved). No code, migration or dependency changes. The authentication completion phase is written so that it does **not** block this roadmap: roles never come from sign-up or metadata, the profile table stays student-specific, and deletion is designed per role (see `auth-completion-plan.md` §3.7).
