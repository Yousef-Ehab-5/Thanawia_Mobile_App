const L = require('./lib');
const { C, F, W, H, T, TR, rect, hline, vline, arrow, dot, pill, chrome, eyebrow, addIcon, LOGO, path } = L;

async function build() {
  const pptx = L.newDeck('Thanawia: DEPI technical appendix');
  const logoH = await L.imgSize(LOGO.hWhite);
  let n = 0;
  const slide = (dark, code, ttl, sub) => {
    const s = pptx.addSlide(); L.bg(s, dark); n++;
    T(s, code, { x: 0.7, y: 0.42, w: 1.2, h: 0.28, size: 11, color: dark ? C.teal : C.tealDeep, font: F.semi, spacing: 2 });
    T(s, ttl, { x: 0.7, y: 0.72, w: 11.9, h: 0.55, size: 26, color: dark ? C.white : C.midnight, font: F.semi });
    if (sub) T(s, sub, { x: 0.7, y: 1.3, w: 11.9, h: 0.3, size: 12.5, color: dark ? C.mutedDark : C.slate });
    chrome(s, n, dark, 'Thanawia  ·  Technical appendix');
    return s;
  };
  const bullets = (s, items, x, y, w, size = 12, gap = 0.5, color = C.ink, dotc = C.tealDeep) => {
    items.forEach((t, i) => { dot(s, x + 0.05, y + i * gap + 0.12, 0.04, dotc); T(s, t, { x: x + 0.2, y: y + i * gap, w: w - 0.2, h: gap, size, color, line: 1.0 }); });
  };
  const label = (s, t, x, y, dark, w = 4) => T(s, t.toUpperCase(), { x, y, w, h: 0.22, size: 9.5, color: dark ? C.teal : C.tealDeep, font: F.semi, spacing: 2 });
  const code = (s, text, x, y, w, h, size = 9.5) => {
    rect(s, x, y, w, h, C.midnight, { round: 0.06 });
    T(s, text, { x: x + 0.18, y: y + 0.12, w: w - 0.3, h: h - 0.2, size, color: 'D6E2FF', font: F.mono, line: 1.0 });
  };
  const box = (s, x, y, w, h, title, body, o = {}) => {
    rect(s, x, y, w, h, o.fill || C.white, { round: 0.06, line: o.line || C.line, lw: o.lw || 1 });
    T(s, title, { x: x + 0.14, y: y + 0.1, w: w - 0.28, h: 0.3, size: o.ts || 12, color: o.tc || C.midnight, font: o.tf || F.semi });
    if (body) T(s, body, { x: x + 0.14, y: y + 0.42, w: w - 0.28, h: h - 0.5, size: o.bs || 10, color: o.bc || C.slate, line: 1.0 });
  };

  // ---------------------------------------------------------------- cover
  {
    const s = pptx.addSlide(); L.bg(s, true); n++;
    const lw = 0.55 * logoH.w / logoH.h;
    s.addImage({ path: LOGO.hWhite, x: 0.8, y: 0.8, w: lw, h: 0.55 });
    eyebrow(s, 'Technical appendix', 0.8, 2.6, true);
    T(s, 'Engineering detail for the discussion.', { x: 0.8, y: 3.0, w: 9, h: 1.6, size: 44, color: C.white, font: F.semi, line: 0.98 });
    T(s, 'Open any slide when the instructor asks. Every statement is taken from the repository, the migrations, the tests and the observed app. Where something is not verified or not built, the slide says so.', { x: 0.8, y: 4.85, w: 7.2, h: 1.1, size: 15, color: C.mutedDark, line: 1.15 });
    const items = ['A1 Flutter architecture', 'A2 Repository structure', 'A3 State management', 'A4 Auth and session', 'A5 Full database inventory', 'A6 Registration states', 'A7 Booking states', 'A8 Booking sequence', 'A9 Functions and concurrency', 'A10 RLS and grants', 'A11 Errors and offline', 'A12 Testing results', 'A13 Technology choices', 'A14 Deployment config', 'A15 Limitations', 'A16 Technology stack'];
    items.forEach((t, i) => { const col = i < 8 ? 0 : 1; const row = i % 8; T(s, t, { x: 8.5 + col * 2.4, y: 1.6 + row * 0.55, w: 2.4, h: 0.4, size: 12, color: C.mutedDark }); });
    T(s, 'Yousef Ehab Disoki  ·  DEPI', { x: 0.8, y: 6.75, w: 6, h: 0.25, size: 10, color: C.mutedDark });
  }

  // ---------------------------------------------------------------- A1 architecture detail
  {
    const s = slide(false, 'A1', 'Detailed Flutter architecture', 'Feature-first MVVM, Riverpod 3, downward-only imports (ADR-001, accepted 13 Nov 2026).');
    const layers = [
      ['lib/core/', 'Pure Dart: Result/Failure, money (piasters), clock, Cairo time, search text, route paths', C.slate],
      ['lib/data/', 'Repository interfaces, Demo + Supabase implementations, immutable models', C.periDeep],
      ['lib/display/', 'Formatters and display-ready values; imports core, data, l10n', C.periDeep],
      ['lib/design_system/', 'Tokens, theme, reusable widgets; imports Flutter, core, brand package only', C.tealDeep],
      ['lib/features/*/presentation/', 'View (*_screen.dart) + ViewModel (*_notifier.dart) + feature widgets', C.midnight],
      ['lib/routing/ · bootstrap · app', 'go_router, tab shell, guards; the composition root (bootstrap.dart)', C.midnight],
    ];
    layers.forEach((l, i) => {
      const y = 1.85 + i * 0.78;
      rect(s, 0.7, y, 6.7, 0.66, C.white, { round: 0.06, line: l[2], lw: 1.4 });
      T(s, l[0], { x: 0.85, y, w: 2.5, h: 0.66, size: 11, color: l[2], font: F.mono, valign: 'middle' });
      T(s, l[1], { x: 3.4, y, w: 3.9, h: 0.66, size: 9.5, color: C.slate, valign: 'middle', line: 1.0 });
    });
    label(s, 'Rules the project enforces', 8.0, 1.85, false);
    bullets(s, [
      'Imports point downward only: core ← data ← display ← features ← app shell',
      'A feature never imports another feature or routing; it navigates by route path',
      'Views never touch Supabase; ViewModels talk only to repositories',
      'Repositories return Result<T>; no raw rows reach a ViewModel',
      'No DateTime.now() in logic: an injected clock and Africa/Cairo time',
      'Money is integer piasters; all user text through l10n (English in V1)',
      'Writes persist first, then publish: no optimistic updates',
    ], 8.0, 2.2, 4.7, 11, 0.62);
    T(s, 'Rules are enforced by review and tests (for example test/policy). No automated import-direction check was found in CI.', { x: 0.7, y: 6.55, w: 11.9, h: 0.3, size: 10, color: C.slate, italic: true });
  }

  // ---------------------------------------------------------------- A2 repo structure
  {
    const s = slide(false, 'A2', 'Actual repository and folder structure', 'Counts taken from the working tree on 9 Dec 2026.');
    code(s, [
      'D:\\Thanawia_app',
      '├─ lib/                  229 Dart files (student app)',
      '│  ├─ core · data · display · design_system · routing · l10n',
      '│  └─ features/  account auth booking books center_profile',
      '│                explore home notifications onboarding',
      '│                registration schedule staff teacher_profile ticket',
      '├─ apps/                 center · teacher · admin dashboards (Flutter Web)',
      '├─ packages/             thanawia_brand · thanawia_dashboard_kit',
      '├─ supabase/             55 migrations · 36 SQL test files · local-postgres',
      '│                        checks · seed · dev · production',
      '├─ test/                 131 test files at the root (core, data, features …)',
      '├─ docs/                 decisions (ADRs) · design · refinement · testing',
      '└─ tool/                 brand assets · release scan · backup · catalog CSV',
    ].join('\n'), 0.7, 1.8, 7.4, 4.6, 11);
    label(s, 'Why it is organized this way', 8.5, 1.85, false);
    bullets(s, [
      'One obvious home for every file: feature-first folders, layers inside',
      'The student app stays Android and iOS only; web is allowed only for the three dashboards',
      'Dashboards reuse the root package and shared kit by path dependency: one booking engine',
      'Database changes only as numbered, version-controlled migrations',
    ], 8.5, 2.2, 4.2, 11, 0.85);
    T(s, 'Test files counted at the repository root only; dashboards and packages have their own test folders.', { x: 0.7, y: 6.55, w: 11.9, h: 0.3, size: 10, color: C.slate, italic: true });
  }

  // ---------------------------------------------------------------- A3 state management
  {
    const s = slide(false, 'A3', 'State-management implementation', 'Riverpod 3.5 (flutter_riverpod): hand-written Notifiers, no code generation, no second DI container.');
    code(s, [
      '// lib/data/auth/auth_repository.dart (excerpt)',
      'final authRequiredProvider = Provider<bool>((ref) => false);',
      '',
      'class PasswordRecoveryNotifier extends Notifier<bool> {',
      '  @override',
      '  bool build() {',
      '    if (!ref.watch(authRequiredProvider)) return false;',
      '    final repository = ref.watch(authRepositoryProvider);',
      '    final subscription = repository',
      '        .passwordRecoveryChanges()',
      '        .listen((value) { state = value; });',
      '    ref.onDispose(() => unawaited(subscription.cancel()));',
      '    return repository.inPasswordRecovery;',
      '  }',
      '}',
    ].join('\n'), 0.7, 1.85, 6.3, 4.4, 11);
    label(s, 'How it fits together', 7.4, 1.85, false);
    bullets(s, [
      'Composition root: bootstrap.dart builds infrastructure (Supabase client, preferences, clock) and overrides placeholder providers that throw if not overridden',
      'One ViewModel (Notifier / AsyncNotifier) per screen: immutable state, intent methods, display-ready values',
      'Repository and infrastructure providers are kept alive; screen state auto-disposes',
      'Tests override providers with ProviderContainer and use the Demo repositories as fakes',
      'go_router listens to providers (sign-in, study gate) to re-run redirects',
    ], 7.4, 2.2, 5.3, 11, 0.82);
    T(s, 'Source: lib/data/auth/auth_repository.dart; lib/bootstrap.dart; ADR-001.', { x: 0.7, y: 6.55, w: 11.9, h: 0.3, size: 10, color: C.slate, italic: true });
  }

  // ---------------------------------------------------------------- A4 auth & session
  {
    const s = slide(false, 'A4', 'Authentication and session lifecycle', 'Supabase Auth with email and password; the student profile is a separate row.');
    const steps = [
      ['Sign up', 'Names, birth date, WhatsApp, study details → Supabase Auth'],
      ['Profile row', 'student_profiles created for students only (migration 28)'],
      ['Session', 'Stored in Android Keystore / iOS Keychain (flutter_secure_storage)'],
      ['Restore', 'repository.restore() at launch; works offline from the saved profile'],
      ['Route guard', 'Not signed in → /sign-in; study details missing → /welcome'],
      ['Sign out / delete', 'Sign-out forgets the saved profile; delete_my_account RPC deletes the account'],
    ];
    steps.forEach((st, i) => {
      const x = 0.7 + (i % 3) * 4.1, y = 1.9 + Math.floor(i / 3) * 1.6;
      box(s, x, y, 3.8, 1.3, `${i + 1}  ${st[0]}`, st[1], { bs: 10.5 });
      if (i % 3 < 2) arrow(s, x + 3.82, y + 0.65, x + 4.08, y + 0.65, C.tealDeep, 1.5);
    });
    label(s, 'Also implemented', 0.7, 5.25, false);
    bullets(s, [
      'Email-confirmation and password-reset links as custom-scheme deep links; PKCE verifiers kept in the secure store',
      'Authorization is separate: roles live in role_grants, never in sign-up data or client code',
    ], 0.7, 5.55, 6.0, 10.5, 0.5);
    label(s, 'Not production-ready yet', 7.0, 5.25, false);
    bullets(s, [
      'Email confirmation is OFF on the development project only',
      'Verified App Links / Universal Links and email delivery are production items',
    ], 7.0, 5.55, 5.7, 10.5, 0.5, C.ink, C.amber);
  }

  // ---------------------------------------------------------------- A5 full DB inventory
  {
    const s = slide(false, 'A5', 'Complete database inventory (59 tables)', 'Hosted development project, public schema; Row Level Security is enabled on every table (read-only check, 9 Dec 2026).');
    const groups = [
      ['Accounts & roles (7)', 'account_profiles · student_profiles · role_grants · role_invitations · staff_invitations · account_suspensions · invitation_attempts'],
      ['Reference & geography (10)', 'areas · countries · governorates · education_systems · grades · academic_tracks · track_options · subjects · track_subjects · academic_years'],
      ['Teachers (7)', 'teachers · teacher_subjects · teacher_profile_details · teacher_links · teacher_agreements · teacher_center_affiliations · teacher_events'],
      ['Centers & branches (4)', 'centers · branches · center_agreements · contact_channels'],
      ['Classes & sessions (12)', 'offerings · offering_grades · schedule_slots · class_details · class_private · class_proposals · class_booking_authorizations · class_booking_events · group_booking_settings · booking_periods · period_sessions · session_changes'],
      ['Registrations (6)', 'registration_policies · registrations · registration_versions · correction_requests · retry_requests · center_registration_authorizations'],
      ['Bookings (2)', 'bookings · payment_records'],
      ['Tickets & attendance (4)', 'ticket_keys · ticket_scans · attendance_records · attendance_events'],
      ['Audit & events (5)', 'audit_log · lifecycle_events · student_events · review_authorship · platform_booking_events'],
      ['Platform (2)', 'platform_flags · maintenance_runs'],
    ];
    groups.forEach((g, i) => {
      const col = i % 2, row = Math.floor(i / 2);
      const ys = [0, 0.9, 1.8, 2.9, 3.8];
      const x = 0.7 + col * 6.05, y = 1.8 + ys[row];
      box(s, x, y, 5.85, row === 2 && col === 0 ? 1.05 : 0.85, g[0], g[1], { bs: 9, ts: 11.5, line: i === 4 || i === 6 ? C.tealDeep : C.line });
    });
    T(s, 'Core integrity links are drawn on main slide 8. Row counts are not shown: the hosted project mixes fictional and real development records.', { x: 0.7, y: 6.55, w: 11.9, h: 0.3, size: 10, color: C.slate, italic: true });
  }

  // ---------------------------------------------------------------- A6 registration states
  {
    const s = slide(false, 'A6', 'Registration state machine', 'Annual registration at one center. Status and fee are separate fields. Source: migrations 6 and 7.');
    const st = (x, y, name, col) => { rect(s, x, y, 1.9, 0.7, C.white, { round: 0.35, line: col, lw: 1.75 }); T(s, name, { x, y, w: 1.9, h: 0.7, size: 14, color: col, font: F.semi, align: 'center', valign: 'middle' }); };
    st(0.9, 3.3, 'pending', C.periDeep); st(4.9, 2.0, 'confirmed', C.tealDeep); st(4.9, 4.7, 'rejected', C.amber); st(8.9, 3.3, 'canceled', C.slate);
    arrow(s, 2.8, 3.5, 4.9, 2.4, C.tealDeep, 1.5); T(s, 'decide_registration (confirm)\nby center staff', { x: 3.0, y: 2.0, w: 1.85, h: 0.5, size: 9.5, color: C.tealDeep, line: 1.0 });
    arrow(s, 2.8, 3.85, 4.9, 4.95, C.amber, 1.5); T(s, 'decide_registration (reject)\nreason required', { x: 2.45, y: 4.75, w: 2.5, h: 0.5, size: 9.5, color: C.amber, line: 1.0 });
    arrow(s, 2.8, 3.65, 8.9, 3.65, C.slate, 1.25, 'dash'); T(s, 'cancel_registration (student)', { x: 5.2, y: 3.35, w: 3.0, h: 0.25, size: 9.5, color: C.slate });
    arrow(s, 6.8, 2.4, 8.9, 3.4, C.slate, 1.25, 'dash');
    // correction loop
    T(s, 'Correction loop: return_registration_for_correction keeps it pending with a message; the student edits (new version).', { x: 0.7, y: 2.15, w: 2.05, h: 1.0, size: 9.5, color: C.periDeep, line: 1.0 });
    label(s, 'Rules enforced by the database', 0.7, 5.75, false);
    T(s, 'One active registration per student, center and academic year (unique index on pending/confirmed)  ·  versioned, correctable submissions  ·  a submission limit with a staff-assisted retry  ·  fee: not_applicable / due / received, never changes the status', { x: 0.7, y: 6.05, w: 11.9, h: 0.6, size: 10.5, color: C.ink, line: 1.05 });
  }

  // ---------------------------------------------------------------- A7 booking states
  {
    const s = slide(false, 'A7', 'Booking state machine', 'Stored statuses are four; what the student sees adds derived views. Payment is a separate field.');
    const st = (x, y, name, col) => { rect(s, x, y, 1.9, 0.7, C.white, { round: 0.35, line: col, lw: 1.75 }); T(s, name, { x, y, w: 1.9, h: 0.7, size: 14, color: col, font: F.semi, align: 'center', valign: 'middle' }); };
    st(0.8, 3.3, 'pending', C.periDeep); st(5.0, 2.0, 'confirmed', C.tealDeep); st(5.0, 4.6, 'rejected', C.amber); st(9.2, 3.3, 'canceled', C.slate);
    arrow(s, 2.7, 3.5, 5.0, 2.4, C.tealDeep, 1.5); T(s, 'decide_booking (confirm):\nconfirmed registration + seat re-check', { x: 2.2, y: 2.25, w: 2.9, h: 0.5, size: 9.5, color: C.tealDeep, line: 1.0 });
    arrow(s, 2.7, 3.85, 5.0, 4.85, C.amber, 1.5); T(s, 'decide_booking (reject)\nreason required', { x: 2.4, y: 4.7, w: 2.5, h: 0.5, size: 9.5, color: C.amber, line: 1.0 });
    arrow(s, 2.7, 3.65, 9.2, 3.65, C.slate, 1.25, 'dash'); T(s, 'cancel_booking (student) · expire_holds (system, hold ended)', { x: 3.3, y: 3.35, w: 5.5, h: 0.25, size: 9.5, color: C.slate });
    arrow(s, 6.9, 2.4, 9.2, 3.4, C.slate, 1.25, 'dash'); T(s, 'cancel_booking (student, before deadline)\ncancel_booking_by_center (reason)', { x: 7.2, y: 2.0, w: 3.6, h: 0.5, size: 9.5, color: C.slate, line: 1.0 });
    label(s, 'What the student sees (derived at read time)', 0.7, 5.5, false, 6);
    ['awaiting', 'confirmed', 'rejected', 'canceled', 'expired', 'completed'].forEach((t, i) => pill(s, t, 0.7 + i * 1.5, 5.85, 1.4, 0.32, { line: C.line, lw: 1, fill: C.white, size: 10, color: C.ink, font: F.reg }));
    T(s, 'A pending booking whose hold has ended is Expired, never "awaiting". payment_status (not_applicable, due, partial, received) is separate; the app takes no money.', { x: 0.7, y: 6.3, w: 11.9, h: 0.5, size: 10.5, color: C.ink, line: 1.05 });
  }

  // ---------------------------------------------------------------- A8 booking sequence (full)
  {
    const s = slide(true, 'A8', 'Booking sequence: request, decision, schedule', 'From the Flutter app to PostgreSQL and back; the center decision is a second, separate transaction.');
    const lx = [1.5, 4.1, 6.9, 9.7, 12.0]; const names = ['Student app', 'request_booking()', 'Tables', 'Center dashboard', 'decide_booking()'];
    const nx = [1.5, 4.1, 6.9, 9.4, 11.9];
    names.forEach((t, i) => {
      rect(s, nx[i] - 0.8, 1.8, 1.6, 0.42, C.panel, { round: 0.06, line: i < 3 ? C.teal : C.peri });
      T(s, t, { x: nx[i] - 0.8, y: 1.8, w: 1.6, h: 0.42, size: 10.5, color: C.white, font: i % 2 === 1 ? F.mono : F.semi, align: 'center', valign: 'middle' });
      vline(s, nx[i], 2.22, 4.35, C.panelLine, 1, 'dash');
    });
    const m = (y, a, b, t, dashed, col) => { arrow(s, nx[a] + (b > a ? 0.04 : -0.04), y, nx[b] + (b > a ? -0.04 : 0.04), y, col || C.teal, 1.4, dashed ? 'dash' : undefined); T(s, t, { x: Math.min(nx[a], nx[b]) + 0.05, y: y - 0.29, w: Math.abs(nx[b] - nx[a]) - 0.1, h: 0.27, size: 9.5, color: C.white, align: 'center', valign: 'bottom' }); };
    m(2.75, 0, 1, '1 rpc(period, key, price?)');
    m(3.2, 1, 2, '2 FOR UPDATE on the period');
    m(3.65, 1, 2, '3 checks, count seats');
    m(4.1, 1, 2, '4 insert pending hold');
    m(4.55, 1, 0, '5 requested / refused', true, C.peri);
    m(5.2, 3, 4, '6 confirm (center staff)');
    m(5.65, 4, 2, '7 lock, re-check seat, confirmed');
    m(6.1, 2, 0, '8 sessions appear in Schedule (read)', true, C.peri);
    T(s, 'Steps 1 to 5: one transaction. Steps 6 and 7: another transaction, which re-checks registration and seats.', { x: 0.7, y: 6.55, w: 11.9, h: 0.28, size: 10, color: C.mutedDark, italic: true });
  }

  // ---------------------------------------------------------------- A9 functions & concurrency
  {
    const s = slide(false, 'A9', 'Database functions and concurrency handling', 'Server functions are security definer with a fixed search_path; they check who is calling.');
    const rows = [
      ['submit_registration', 'Creates or updates the versioned registration; enforces limits and idempotency'],
      ['request_booking', 'Locks the period row, checks, inserts a pending hold; idempotency key'],
      ['decide_booking', 'Center only: locks, re-checks registration and confirmed seats, then decides'],
      ['cancel_booking / _by_center', 'Student before the deadline; center with a reason'],
      ['expire_holds · period_availability', 'Expiry and seats computed from data (derive, do not store)'],
    ];
    rows.forEach((r, i) => {
      const y = 1.85 + i * 0.62;
      hline(s, 0.7, y, 7.2, C.line);
      T(s, r[0], { x: 0.7, y: y + 0.08, w: 2.6, h: 0.5, size: 10.5, color: C.tealDeep, font: F.mono, line: 1.0 });
      T(s, r[1], { x: 3.4, y: y + 0.08, w: 4.5, h: 0.5, size: 10, color: C.ink, line: 1.0 });
    });
    code(s, [
      '-- request_booking (migration 7), simplified',
      'select * into p from public.booking_periods',
      '  where id = p_period_id for update;   -- serialize this period',
      '-- replay? registered? already booked? overlapping?',
      'select * from public.period_availability(p.id, at_time);',
      'insert into public.bookings (...) values (...);',
      '-- unique (student_id, idempotency_key)',
      '-- unique (student_id, period_id) where pending/confirmed',
    ].join('\n'), 8.2, 1.85, 4.6, 2.5, 9);
    label(s, 'Evidence of concurrency testing', 0.7, 5.1, false);
    bullets(s, [
      'concurrency_test.py: 12 students, 3 seats, real connections, plus a --no-lock control built to lose. Recorded in the project docs: 3 booked, 9 refused; same request x8 = 1 booking',
      'booking_protection_concurrency.py and booking_packages_concurrency.py for later migrations (local PostgreSQL)',
    ], 0.7, 5.4, 7.4, 10, 0.62);
    T(s, 'Not re-run for this presentation. Migration 55 (booking packages: class row locked before package row) is tested locally and not applied to the hosted project.', { x: 8.2, y: 4.5, w: 4.6, h: 0.8, size: 9.5, color: C.amber, italic: true, line: 1.0 });
  }

  // ---------------------------------------------------------------- A10 RLS & grants
  {
    const s = slide(false, 'A10', 'Row Level Security and database grants', 'Two layers: table privileges first, then row policies. Functions are closed by default.');
    code(s, [
      '-- migration 6 (registration and booking)',
      'revoke all on public.registrations, public.bookings',
      '  from anon, authenticated;',
      'grant select on public.registrations, public.bookings',
      '  to authenticated;                    -- no insert/update grant',
      '',
      'create policy "students read their bookings"',
      '  on public.bookings for select to authenticated',
      '  using (student_id = (select auth.uid()));',
      '',
      'revoke all on function public.request_booking(text, text)',
      '  from public, anon;',
      'grant execute on function public.request_booking(text, text)',
      '  to authenticated;',
    ].join('\n'), 0.7, 1.85, 6.6, 4.5, 11);
    label(s, 'What this guarantees', 7.7, 1.85, false);
    bullets(s, [
      'A student can read only their own registrations and bookings; center members read only their center',
      'Nobody writes booking or status columns directly; changes go through functions that check the caller',
      'The public anon key can read published catalog data only',
      'Roles (center, teacher, admin) come from role_grants, checked in the database; administrators get no bypass of center or teacher checks',
      'RLS is on every public table; later migrations tuned policies (one auth.uid() lookup per query, migration 25) and column privacy (migration 43)',
    ], 7.7, 2.2, 5.0, 10.5, 0.8);
    T(s, 'Policy and grant text is quoted from supabase/migrations/20261126000006_registration_booking.sql.', { x: 0.7, y: 6.55, w: 11.9, h: 0.3, size: 10, color: C.slate, italic: true });
  }

  // ---------------------------------------------------------------- A11 errors & offline
  {
    const s = slide(false, 'A11', 'Error handling and offline behavior', 'Expected failures are values, not exceptions: Result<T> with a closed set of Failure kinds.');
    code(s, [
      'sealed class Result<T>  → Ok<T> | Err<T>',
      'sealed class Failure    → NotFoundFailure',
      '                        | OfflineFailure',
      '                        | UnexpectedFailure',
      '',
      '// StudentRecords.guard(): wraps repository reads',
      'try { return Ok(await read()); }',
      'on RecordNotFound { return Err(NotFoundFailure()); }',
      'on Object catch (e) { return Err(catalogFailure(e)); }',
    ].join('\n'), 0.7, 1.85, 5.8, 3.4, 11.5);
    label(s, 'Behavior', 6.9, 1.85, false);
    bullets(s, [
      'Every data screen handles loading, empty, error (with Retry) and offline states',
      'A server refusal (for example no_seats) is a normal outcome: mapped to a message by booking_server_codes.dart',
      'Idempotency key: a retry after a lost response never creates a second booking',
      'Identical overlapping reads share one request; nothing is cached past its answer',
      'Areas are cached on the device and refreshed every 5 minutes',
      'Live updates listen only while the app is in the foreground; a signal triggers a re-read',
    ], 6.9, 2.2, 5.8, 10.5, 0.66);
    T(s, 'Tests cover offline failures becoming a Retry state, and sign-out forgetting the saved profile even offline.', { x: 0.7, y: 5.5, w: 5.8, h: 0.6, size: 10.5, color: C.ink, line: 1.05 });
  }

  // ---------------------------------------------------------------- A12 testing results
  {
    const s = slide(false, 'A12', 'Testing strategy and verified results', 'Run on 9 Dec 2026 on the working tree; logs are in editable_sources/logs.');
    const rows = [
      ['Student app (root)', '2,132 passed', '63 skipped · 0 failed', 'unit, widget, journey, policy, performance'],
      ['Center Dashboard', '65 passed', '0 failed', 'Flutter Web app'],
      ['Teacher Dashboard', '34 passed', '0 failed', 'Flutter Web app'],
      ['Admin Dashboard', '74 passed', '2 skipped · 0 failed', 'Flutter Web app'],
      ['Shared dashboard kit', '34 passed', '0 failed', 'packages/thanawia_dashboard_kit'],
      ['Static analysis', 'No issues found', 'flutter analyze (71 s)', 'student app'],
    ];
    rows.forEach((r, i) => {
      const y = 1.85 + i * 0.5;
      hline(s, 0.7, y, 8.4, C.line);
      T(s, r[0], { x: 0.7, y: y + 0.1, w: 2.2, h: 0.3, size: 11, color: C.midnight, font: F.semi });
      T(s, r[1], { x: 2.95, y: y + 0.1, w: 1.8, h: 0.3, size: 11, color: C.tealDeep, font: F.semi });
      T(s, r[2], { x: 4.75, y: y + 0.1, w: 2.0, h: 0.3, size: 10, color: C.ink });
      T(s, r[3], { x: 6.7, y: y + 0.1, w: 2.5, h: 0.3, size: 9.5, color: C.slate });
    });
    T(s, 'Total: 2,339 passed, 65 skipped, 0 failed. The skipped tests need a local API or database.', { x: 0.7, y: 4.95, w: 8.4, h: 0.3, size: 11, color: C.ink, font: F.semi });
    label(s, 'In the repository, not re-run here', 9.5, 1.85, false);
    bullets(s, [
      '36 SQL test files (rules, RLS, overbooking, security)',
      'Real-connection race tests (Python)',
      'Local PostgREST integration tests',
      'Hosted checks recorded in docs',
    ], 9.5, 2.2, 3.2, 10.5, 0.62);
    label(s, 'Manual testing', 0.7, 5.45, false);
    T(s, 'Emulator runs against the hosted project and the in-memory demo (this deck). Some manual acceptance checks (for example Q1d and Q2 to Q5) are recorded as pending and are not claimed as passed.', { x: 0.7, y: 5.75, w: 11.9, h: 0.7, size: 10.5, color: C.ink, line: 1.05 });
  }

  // ---------------------------------------------------------------- A13 technology selection
  {
    const s = slide(false, 'A13', 'Technology selection and alternatives', 'Which choices are documented decisions and which are retrospective justifications.');
    const rows = [
      ['Flutter', 'Native Android/iOS, React Native', 'One codebase for two platforms and three web dashboards', 'Product decision; no formal comparison recorded'],
      ['Supabase', 'Firebase, own API server', 'PostgreSQL + RLS + Auth + Realtime hosted', 'Owner decision; justification is retrospective'],
      ['PostgreSQL', 'Document databases', 'Relational integrity, transactions, row locks', 'Follows from the data model'],
      ['Riverpod 3', 'BLoC, Provider', 'State and DI in one mechanism, testable', 'ADR-001 (accepted 13 Nov 2026)'],
      ['go_router', 'Navigator 1.0', 'Declarative routes, redirects, tab shell', 'Documented in app_router.dart'],
      ['Repository interfaces', 'Calling Supabase from widgets', 'Swap demo and Supabase; test offline', 'ADR-001'],
    ];
    const cols = [0.7, 2.7, 5.1, 8.7]; const widths = [1.9, 2.3, 3.5, 4.0];
    ['Choice', 'Alternatives', 'Why it fits', 'Evidence / status'].forEach((h, i) => T(s, h.toUpperCase(), { x: cols[i], y: 1.8, w: widths[i], h: 0.22, size: 9, color: C.tealDeep, font: F.semi, spacing: 1.5 }));
    rows.forEach((r, i) => {
      const y = 2.15 + i * 0.7;
      hline(s, 0.7, y, 12.0, C.line);
      r.forEach((c, j) => T(s, c, { x: cols[j], y: y + 0.1, w: widths[j] - 0.1, h: 0.55, size: j === 0 ? 13 : 11.5, color: j === 0 ? C.midnight : C.ink, font: j === 0 ? F.semi : F.reg, line: 1.0 }));
    });
    T(s, 'Not every alternative was evaluated during development; this table does not claim that.', { x: 0.7, y: 6.5, w: 11.9, h: 0.3, size: 10, color: C.slate, italic: true });
  }

  // ---------------------------------------------------------------- A14 deployment configuration
  {
    const s = slide(false, 'A14', 'Deployment configuration', 'Build-time configuration; no secrets in the repository.');
    box(s, 0.7, 1.85, 3.9, 2.0, 'Build configuration', 'flutter run --dart-define-from-file=env/*.json. Files are git-ignored and hold only the publishable key.', { bs: 12 });
    box(s, 4.8, 1.85, 3.9, 2.0, 'Environment guard', 'APP_ENV development / production. A release build without it refuses to start; production must name its own project and refuses every development switch.', { bs: 12 });
    box(s, 8.9, 1.85, 3.8, 2.0, 'Android identity', 'Application ID com.thanawia.app; debug builds com.thanawia.app.dev. Release signing reads a git-ignored key.properties.', { bs: 12 });
    box(s, 0.7, 4.05, 3.9, 1.9, 'Hosted backend (development)', 'One Supabase development project. Migrations 1 to 54 listed in its history (read-only check, 9 Dec 2026); 55 is local only.', { bs: 12 });
    box(s, 4.8, 4.05, 3.9, 1.9, 'Maintenance jobs', 'Supabase Cron on the development project: expire holds every 5 minutes, prune signals daily.', { bs: 12 });
    box(s, 8.9, 4.05, 3.8, 1.9, 'Not done', 'No production project, no store release, no web deployment, no purchase. Real bookings stay disabled by a platform flag that has no setter.', { bs: 12, line: C.amber });
    T(s, 'Source: lib/core/app_environment.dart, android/app/build.gradle, docs/production, supabase/README.md.', { x: 0.7, y: 6.3, w: 11.9, h: 0.3, size: 10, color: C.slate, italic: true });
  }

  // ---------------------------------------------------------------- A15 limitations
  {
    const s = slide(false, 'A15', 'Known limitations and future improvements', 'Stated plainly, because they will be asked.');
    label(s, 'Limitations today', 0.7, 1.8, false);
    bullets(s, [
      'Prototype on a development backend; no production project, no store release',
      'Real bookings and real annual registration are disabled until centers sign written agreements',
      'Email confirmation is off on development; email delivery is a production setup item',
      'Some manual acceptance checks are pending (Q1d, Q2 to Q5; checklist items T1 to T6)',
      'Booking packages (migration 55) are built and tested locally, not yet applied to hosted',
      'English only; no Arabic UI in V1; no parent-managed accounts; no online payments',
      'iOS builds need a Mac or cloud macOS service; only Android was run here',
      'Demo screens show fictional teachers; the QR ticket in demo is a labelled placeholder',
    ], 0.7, 2.1, 6.4, 10.5, 0.52, C.ink, C.amber);
    label(s, 'Next steps', 7.6, 1.8, false);
    bullets(s, [
      'Finish manual acceptance tests',
      'Prepare a separate production environment and signed builds',
      'Pilot with one real center and written agreement',
      'Educational materials marketplace (future)',
      'Expanded center coverage and teacher onboarding (future)',
      'Booking experience improvements from pilot feedback',
    ], 7.6, 2.1, 5.1, 10.5, 0.55);
  }

  // ---------------------------------------------------------------- A16 stack
  {
    const s = slide(false, 'A16', 'Actual technology stack', 'Versions from pubspec.yaml and the migration history.');
    const groups = [
      ['Client', ['Flutter 3.44.6 · Dart 3.12.2', 'flutter_riverpod 3.5.0', 'go_router 18.1.4', 'supabase_flutter 2.18.3', 'flutter_secure_storage 11.2.0', 'shared_preferences 2.5.6 · intl 0.20.2', 'qr_flutter · url_launcher 6.3.3 · simple_icons', 'Lexend / Readex Pro fonts (bundled)']],
      ['Backend (Supabase)', ['PostgreSQL with RLS and SQL functions', 'Supabase Auth', 'PostgREST API', 'Realtime (student and teacher signals)', 'Storage (catalog photos)', 'Cron (maintenance jobs)', '55 migrations in the repository']],
      ['Dashboards and tooling', ['3 Flutter Web dashboards (center, teacher, admin)', 'Shared packages: brand, dashboard kit', 'Node: brand asset generation', 'Python + local PostgreSQL: SQL and race tests', 'Git · VS Code · Windows 11', 'Android emulator (iOS not run)']],
    ];
    groups.forEach((g, i) => {
      const x = 0.7 + i * 4.1;
      T(s, g[0].toUpperCase(), { x, y: 1.85, w: 3.8, h: 0.22, size: 9.5, color: C.tealDeep, font: F.semi, spacing: 2 });
      hline(s, x, 2.15, 3.8, C.midnight, 1.25);
      bullets(s, g[1], x, 2.35, 3.8, 13, 0.62);
    });
  }

  const out = path.join(L.ROOT, 'Thanawia_Technical_Appendix.pptx');
  await pptx.writeFile({ fileName: out });
  console.log('wrote', out);
}
build().catch((e) => { console.error(e); process.exit(1); });
