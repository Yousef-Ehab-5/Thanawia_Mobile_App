const L = require('./lib');
const { C, F, W, H, T, TR, rect, hline, vline, arrow, dot, pill, chrome, eyebrow, title, phone, phoneWidth, addIcon, LOGO, path, fs } = L;
const notes = require('./content_en');

const SHOTS = path.join(__dirname, 'screenshots');
const shot = async (name) => L.roundedShot(path.join(SHOTS, name + '.png'), 'r_' + name);

async function build() {
  const pptx = L.newDeck('Thanawia: DEPI final project');
  const S = {};
  for (const n of ['s02_home', 's03_explore', 's03b_explore_centers', 's04_teacher', 's06_periods', 's07c_review_ready', 's08_register_keep', 's11b_booking_pending', 's12_profile', 's13_schedule', 's14_ticket', 's15_booking_confirmed', 's16_center', 's01b_signup', 's01_signin', 's00_splash']) S[n] = await shot(n);
  const logoH = await L.imgSize(LOGO.hWhite);
  const logoD = await L.imgSize(LOGO.hDark);
  const depiPath = path.join(__dirname, 'assets', 'depi_logo.png');
  const hasDepi = fs.existsSync(depiPath);
  const addNotes = (slide, i) => {
    const s = notes[i];
    slide.addNotes(`[${s.title}  |  about ${Math.floor(s.secs / 60)}:${String(s.secs % 60).padStart(2, '0')}]\n\n` + s.script.join('\n\n') + '\n\nTransition: ' + s.transition);
  };

  // =============================================================== 01 COVER (dark)
  {
    const s = pptx.addSlide(); L.bg(s, true);
    // quiet background rings behind the phones
    s.addShape('ellipse', { x: 7.6, y: 0.2, w: 7.2, h: 7.2, fill: { type: 'none' }, line: { color: C.panelLine, width: 1 } });
    s.addShape('ellipse', { x: 8.7, y: 1.3, w: 5.0, h: 5.0, fill: { type: 'none' }, line: { color: C.panelLine, width: 0.75, dashType: 'dash' } });
    // phones
    phone(s, S.s03_explore, 6.95, 2.55, 5.4, { dark: true });
    phone(s, S.s13_schedule, 10.9, 2.25, 5.6, { dark: true });
    phone(s, S.s02_home, 8.85, 1.35, 6.4, { dark: true });
    // logo + program
    const lw = 0.62 * logoH.w / logoH.h;
    s.addImage({ path: LOGO.hWhite, x: 0.8, y: 0.7, w: lw, h: 0.62 });
    eyebrow(s, 'DEPI final project', 0.8, 2.0, true);
    TR(s, [
      { text: 'Find. Compare.', options: { breakLine: true } },
      { text: 'Book. Learn', options: {} }, { text: '.', options: { color: C.teal } },
    ], { x: 0.8, y: 2.4, w: 6.4, h: 2.0, size: 54, color: C.white, font: F.semi, line: 0.95 });
    T(s, "Connecting Egypt's secondary school students with the right teachers and educational centers.", { x: 0.8, y: 4.55, w: 5.6, h: 1.0, size: 19, color: C.mutedDark, line: 1.1 });
    hline(s, 0.8, 5.85, 5.6, C.panelLine);
    const meta = [['Presenter', 'Yousef Ehab Disoki'], ['Track', 'Cross-Platform\nMobile App Developer'], ['Industry', 'Educational Technology\n(EdTech), Egypt']];
    meta.forEach((m, i) => {
      const x = 0.8 + i * 1.95;
      T(s, m[0].toUpperCase(), { x, y: 6.05, w: 1.9, h: 0.22, size: 9, color: C.teal, font: F.semi, spacing: 2 });
      T(s, m[1], { x, y: 6.3, w: 1.85, h: 0.6, size: 11.5, color: C.white, font: F.reg, line: 1.0 });
    });
    // DEPI attribution (official logo slot: assets/depi_logo.png; otherwise plain text, never a redraw)
    if (hasDepi) {
      const d = await L.imgSize(depiPath); const dh = 0.55;
      rect(s, 11.0, 0.55, d.w / d.h * dh + 0.3, dh + 0.2, C.white, { round: 0.08 });
      s.addImage({ path: depiPath, x: 11.15, y: 0.65, w: d.w / d.h * dh, h: dh });
    } else {
      T(s, 'DEPI  ·  Digital Egypt Pioneers Initiative', { x: 7.0, y: 0.78, w: 5.5, h: 0.3, size: 11, color: C.mutedDark, align: 'right', font: F.reg, spacing: 1 });
    }
    addNotes(s, 0);
  }

  // =============================================================== 02 PROBLEM (light)
  {
    const s = pptx.addSlide(); L.bg(s, false);
    eyebrow(s, 'The problem', 0.8, 0.7, false);
    T(s, "Choosing a class means piecing it together from scattered sources.", { x: 0.8, y: 1.15, w: 5.0, h: 2.6, size: 36, color: C.midnight, font: F.semi, line: 0.98 });
    T(s, 'A student looks across flyers, social pages and phone calls, then arranges registration and seats by hand.', { x: 0.8, y: 3.85, w: 4.7, h: 1.0, size: 16, color: C.slate, line: 1.15 });
    T(s, 'WHERE THE INFORMATION LIVES TODAY', { x: 0.8, y: 5.3, w: 5, h: 0.25, size: 9.5, color: C.slate, font: F.semi, spacing: 2 });
    const chips = ['Flyers', 'Social pages', 'Phone calls', 'Group chats'];
    let cx = 0.8; chips.forEach((c) => { const w = 0.35 + c.length * 0.095; pill(s, c, cx, 5.65, w, 0.38, { line: C.line, lw: 1, fill: C.white, size: 11, color: C.ink, font: F.reg }); cx += w + 0.12; });
    const rows = [
      ['01', 'Fragmented information', 'Teachers, centers, prices and schedules are spread across flyers, pages and calls.', 'search'],
      ['02', 'Hard to find the right teacher', 'There is no single place to compare teachers by subject, grade, area and price.', 'users'],
      ['03', 'Manual registration and booking', 'Seats are reserved by phone or message, with no shared view of availability.', 'clipboard'],
      ['04', 'Disorganized schedules', 'Lessons are tracked in chats and memory, with no single personal timetable.', 'calendar'],
    ];
    for (let i = 0; i < rows.length; i++) {
      const y = 1.0 + i * 1.42;
      hline(s, 6.7, y, 5.9, C.line, 1);
      T(s, rows[i][0], { x: 6.7, y: y + 0.28, w: 0.8, h: 0.6, size: 30, color: C.peri, font: F.light });
      await addIcon(s, rows[i][3], 12.05, y + 0.3, 0.5, C.tealDeep);
      T(s, rows[i][1], { x: 7.6, y: y + 0.26, w: 4.3, h: 0.4, size: 19, color: C.midnight, font: F.semi });
      T(s, rows[i][2], { x: 7.6, y: y + 0.72, w: 4.4, h: 0.6, size: 13, color: C.slate, line: 1.1 });
    }
    hline(s, 6.7, 1.0 + 4 * 1.42, 5.9, C.line, 1);
    T(s, 'Problem framing from the project brief. No market statistics are claimed.', { x: 6.7, y: 6.85, w: 5.9, h: 0.25, size: 9.5, color: C.slate, italic: true });
    chrome(s, 2, false); addNotes(s, 1);
  }

  // =============================================================== 03 SOLUTION (dark)
  {
    const s = pptx.addSlide(); L.bg(s, true);
    eyebrow(s, 'The solution', 0.8, 0.7, true);
    T(s, 'One platform between students and the classes they want.', { x: 0.8, y: 1.15, w: 7.6, h: 1.4, size: 34, color: C.white, font: F.semi, line: 0.98 });
    // flow
    const fy = 3.0;
    rect(s, 0.8, fy, 2.35, 1.5, C.panel, { round: 0.12, line: C.panelLine });
    await addIcon(s, 'users', 1.0, fy + 0.2, 0.5, C.peri);
    T(s, 'Students & parents', { x: 1.0, y: fy + 0.8, w: 2.1, h: 0.3, size: 14, color: C.white, font: F.semi });
    T(s, 'Find · compare · book', { x: 1.0, y: fy + 1.1, w: 2.1, h: 0.25, size: 10.5, color: C.mutedDark });
    arrow(s, 3.2, fy + 0.75, 3.85, fy + 0.75, C.teal, 1.75); arrow(s, 3.85, fy + 0.75, 3.2, fy + 0.75, C.teal, 1.75);
    s.addShape('ellipse', { x: 3.9, y: fy - 0.15, w: 1.8, h: 1.8, fill: { color: C.panel }, line: { color: C.teal, width: 1.5 } });
    s.addImage({ path: LOGO.symWhite, x: 4.28, y: fy + 0.22, w: 1.04, h: 1.04 * 0.82 });
    T(s, 'Thanawia', { x: 3.9, y: fy + 1.72, w: 1.8, h: 0.3, size: 14, color: C.white, font: F.semi, align: 'center' });
    arrow(s, 5.75, fy + 0.75, 6.4, fy + 0.75, C.teal, 1.75); arrow(s, 6.4, fy + 0.75, 5.75, fy + 0.75, C.teal, 1.75);
    rect(s, 6.45, fy, 2.35, 1.5, C.panel, { round: 0.12, line: C.panelLine });
    await addIcon(s, 'building', 6.65, fy + 0.2, 0.5, C.peri);
    T(s, 'Teachers &\neducational centers', { x: 6.65, y: fy + 0.75, w: 2.1, h: 0.5, size: 13, color: C.white, font: F.semi, line: 0.95 });
    T(s, 'Reach · organize', { x: 6.65, y: fy + 1.2, w: 2.1, h: 0.25, size: 10.5, color: C.mutedDark });
    // capabilities
    const caps = [['search', 'Discover\nteachers'], ['building', 'Explore\ncenters'], ['layers', 'Compare\nclasses'], ['clipboard', 'Register\nand book'], ['calendar', 'Manage\nschedule']];
    hline(s, 0.8, 5.4, 8.0, C.panelLine);
    for (let i = 0; i < caps.length; i++) {
      const x = 0.8 + i * 1.62;
      await addIcon(s, caps[i][0], x, 5.62, 0.38, C.teal);
      T(s, caps[i][1], { x, y: 6.08, w: 1.5, h: 0.5, size: 11.5, color: C.white, line: 1.0 });
    }
    T(s, 'Students hold the accounts today; parent-managed accounts are planned for later.', { x: 0.8, y: 6.55, w: 7.6, h: 0.22, size: 9.5, color: C.mutedDark, italic: true });
    // hero phone (real app)
    phone(s, S.s02_home, 9.55, 1.1, 6.6, { dark: true });
    T(s, 'Real app screenshot · fictional demo data', { x: 9.4, y: 0.62, w: 3.3, h: 0.22, size: 9, color: C.mutedDark, align: 'left' });
    chrome(s, 3, true); addNotes(s, 2);
  }

  // =============================================================== 04 TARGET MARKET (light)
  {
    const s = pptx.addSlide(); L.bg(s, false);
    eyebrow(s, 'Target market and business value', 0.8, 0.55, false);
    T(s, 'Built for secondary-school students in Egypt.', { x: 0.8, y: 0.95, w: 11.8, h: 0.7, size: 30, color: C.midnight, font: F.semi });
    const cols = [
      ['user', 'Students', ['Find teachers by subject, grade and area', 'See class times and prices up front', 'Book and track classes in one place']],
      ['users', 'Parents', ['Clear class information', 'Visible booking status', 'Parent-managed accounts: planned, not built']],
      ['chat', 'Teachers', ['Greater digital visibility', 'Organized class bookings', 'Teacher Dashboard (web): built']],
      ['building', 'Educational centers', ['Simpler student registration', 'Seat and booking control', 'Center Dashboard (web): built']],
    ];
    for (let i = 0; i < cols.length; i++) {
      const x = 0.8 + i * 3.0;
      await addIcon(s, cols[i][0], x, 1.95, 0.46, C.tealDeep);
      T(s, cols[i][1], { x, y: 2.55, w: 2.7, h: 0.35, size: 18, color: C.midnight, font: F.semi });
      cols[i][2].forEach((b, j) => {
        T(s, b, { x, y: 3.05 + j * 0.52, w: 2.65, h: 0.5, size: 12.5, color: j === 2 && i > 0 ? C.periDeep : C.ink, line: 1.05 });
      });
    }
    T(s, 'EXPECTED BENEFITS: NOT MEASURED OUTCOMES', { x: 0.8, y: 4.75, w: 6, h: 0.22, size: 9, color: C.slate, font: F.semi, spacing: 2 });
    // reference band (dark)
    rect(s, 0.6, 5.1, 12.13, 1.85, C.midnight, { round: 0.1 });
    const colx = [0.95, 4.9, 8.1];
    T(s, 'ACADEMIC SYSTEMS', { x: colx[0], y: 5.3, w: 3.5, h: 0.22, size: 9.5, color: C.teal, font: F.semi, spacing: 2 });
    ['Thanaweya Amma', 'Egyptian Baccalaureate'].forEach((t, i) => pill(s, t, colx[0] + [0, 1.75][i], 5.65, [1.6, 2.0][i], 0.4, { line: C.peri, lw: 1, color: C.white, size: 11 }));
    T(s, 'Track groups: 4 for each system, in the reference data', { x: colx[0], y: 6.2, w: 3.8, h: 0.4, size: 10.5, color: C.mutedDark, line: 1.05 });
    T(s, 'ACADEMIC GRADES', { x: colx[1], y: 5.3, w: 3, h: 0.22, size: 9.5, color: C.teal, font: F.semi, spacing: 2 });
    ['Secondary 1', 'Secondary 2', 'Secondary 3'].forEach((t, i) => pill(s, t, colx[1] + i * 1.05, 5.65, 0.98, 0.4, { line: C.peri, lw: 1, color: C.white, size: 10.5 }));
    T(s, 'First, Second and Third Secondary', { x: colx[1], y: 6.2, w: 3.2, h: 0.3, size: 10.5, color: C.mutedDark });
    T(s, 'VERIFIED AGAINST', { x: colx[2], y: 5.3, w: 4, h: 0.22, size: 9.5, color: C.teal, font: F.semi, spacing: 2 });
    T(s, 'Reference data in the first database migration (education_systems, grades, academic_tracks).', { x: colx[2], y: 5.62, w: 4.3, h: 0.9, size: 12, color: C.white, line: 1.1 });
    chrome(s, 4, false); addNotes(s, 3);
  }

  // =============================================================== 05 FEATURES (dark)
  {
    const s = pptx.addSlide(); L.bg(s, true);
    phone(s, S.s03_explore, 0.85, 1.25, 5.9, { dark: true });
    phone(s, S.s02_home, 3.45, 0.85, 6.3, { dark: true });
    eyebrow(s, 'Core application features', 6.6, 0.7, true);
    T(s, 'Six modules behind four tabs.', { x: 6.6, y: 1.05, w: 6.2, h: 0.7, size: 32, color: C.white, font: F.semi });
    const mods = [
      ['lock', 'Authentication & personalization', 'Sign-up and sign-in; study details scope Home.'],
      ['search', 'Teacher discovery', 'Search, filters, profiles with classes and prices.'],
      ['building', 'Educational center discovery', 'Centers, branches, classes and schedules.'],
      ['clipboard', 'Registration & booking', 'Annual registration, class booking, seat holds.'],
      ['calendar', 'Personal schedule', 'Confirmed sessions, notifications, QR ticket.'],
      ['gear', 'Account management', 'Profile, study preferences, account deletion.'],
    ];
    for (let i = 0; i < 6; i++) {
      const col = i % 2, row = Math.floor(i / 2);
      const x = 6.6 + col * 3.15, y = 2.1 + row * 1.35;
      await addIcon(s, mods[i][0], x, y, 0.36, C.teal);
      T(s, mods[i][1], { x: x + 0.5, y: y - 0.02, w: 2.55, h: 0.5, size: 13, color: C.white, font: F.semi, line: 0.95 });
      T(s, mods[i][2], { x: x + 0.5, y: y + (i === 0 ? 0.62 : 0.34), w: 2.55, h: 0.65, size: 11, color: C.mutedDark, line: 1.05 });
    }
    // nav strip
    rect(s, 6.6, 6.25, 6.1, 0.55, C.panel, { round: 0.27, line: C.panelLine });
    ['Home', 'Explore', 'Schedule', 'Profile'].forEach((t, i) => {
      T(s, t, { x: 6.6 + i * 1.525, y: 6.25, w: 1.525, h: 0.55, size: 13, color: i === 0 ? C.teal : C.white, font: F.semi, align: 'center', valign: 'middle' });
      if (i) vline(s, 6.6 + i * 1.525, 6.4, 0.25, C.panelLine);
    });
    chrome(s, 5, true, ' '); addNotes(s, 4);
  }

  // =============================================================== 06 JOURNEY (light)
  {
    const s = pptx.addSlide(); L.bg(s, false);
    eyebrow(s, 'Mobile experience and user journey', 0.8, 0.5, false);
    T(s, 'From a new account to a confirmed schedule.', { x: 0.8, y: 0.8, w: 11, h: 0.65, size: 28, color: C.midnight, font: F.semi });
    const steps = [
      ['01', 'Create account', 's01b_signup', 'Study details personalize Home'],
      ['02', 'Discover teachers', 's03_explore', 'Filter by area and grade'],
      ['03', 'Select center & class', 's06_periods', 'Group, period, price, seats'],
      ['04', 'Register', 's08_register_keep', 'Once a year, per center'],
      ['05', 'Book', 's11b_booking_pending', 'Pending: seat held (48 h default)'],
      ['06', 'Confirmed', 's15_booking_confirmed', 'The center confirms it'],
      ['07', 'My schedule', 's13_schedule', 'Sessions, status, QR ticket'],
    ];
    const ph = 3.3; const pw = phoneWidth(S.s13_schedule, ph); const gap = 0.2; const total = steps.length * pw + (steps.length - 1) * gap;
    const x0 = (W - total) / 2;
    // connector line behind step numbers
    hline(s, x0 + pw / 2, 1.78, total - pw, C.line, 1.5);
    steps.forEach((st, i) => {
      const x = x0 + i * (pw + gap);
      dot(s, x + pw / 2, 1.78, 0.12, i === 6 ? C.teal : C.periDeep);
      T(s, st[0], { x, y: 1.95, w: pw, h: 0.2, size: 9, color: C.slate, align: 'center', font: F.semi, spacing: 1 });
      phone(s, S[st[2]], x, 2.2, ph, { dark: false });
      T(s, st[1], { x: x - 0.08, y: 2.2 + ph + 0.14, w: pw + 0.16, h: 0.3, size: 11, color: C.midnight, font: F.semi, align: 'center', line: 0.95 });
      T(s, st[3], { x: x - 0.08, y: 2.2 + ph + 0.46, w: pw + 0.16, h: 0.42, size: 9, color: C.slate, align: 'center', line: 1.0 });
    });
    // registration vs booking callout
    hline(s, 0.8, 6.43, 11.73, C.line, 1);
    T(s, 'Registration ≠ booking. Registration creates the student record at a center for the year; booking reserves one class period. Both stay pending until center staff decide. Screens: Android emulator, fictional demo data, simulated center.', { x: 0.8, y: 6.5, w: 11.73, h: 0.4, size: 10.5, color: C.ink, line: 1.05 });
    chrome(s, 6, false); addNotes(s, 5);
  }

  // =============================================================== 07 ARCHITECTURE (dark)
  {
    const s = pptx.addSlide(); L.bg(s, true);
    eyebrow(s, 'System architecture', 0.8, 0.5, true);
    T(s, 'Feature-first MVVM, rules on the server.', { x: 0.8, y: 0.85, w: 11.5, h: 0.6, size: 28, color: C.white, font: F.semi });
    const layers = [
      ['Student mobile app', 'Flutter 3.44 · Dart 3.12 · Android and iOS from one codebase', 'client'],
      ['Views', 'features/*/presentation/*_screen.dart: render and forward taps', 'client'],
      ['ViewModels', 'Riverpod 3 Notifiers: state, intents, display-ready values', 'client'],
      ['Repositories', 'Interfaces with Demo and Supabase versions → Result<T>', 'client'],
      ['Supabase', 'Auth · REST API (PostgREST) · Realtime · supabase_flutter 2.18', 'server'],
      ['PostgreSQL functions', 'request_booking, decide_booking … security definer + RLS', 'server'],
      ['PostgreSQL database', 'Relational tables · constraints · unique indexes · row locks', 'server'],
    ];
    const y0 = 1.75, ph = 0.6, pitch = 0.76, x = 1.15, w = 6.9;
    layers.forEach((l, i) => {
      const y = y0 + i * pitch; const col = l[2] === 'client' ? C.peri : C.teal;
      rect(s, x, y, w, ph, C.panel, { round: 0.08, line: col, lw: 1.25 });
      T(s, l[0], { x: x + 0.2, y, w: 1.95, h: ph, size: 12.5, color: C.white, font: F.semi, valign: 'middle' });
      T(s, l[1], { x: x + 2.15, y, w: w - 2.3, h: ph, size: 10.5, color: C.mutedDark, valign: 'middle', line: 1.0 });
      if (i < layers.length - 1) T(s, '↓', { x: x + w / 2 - 0.2, y: y + ph - 0.02, w: 0.4, h: 0.2, size: 11, color: C.slate, align: 'center', valign: 'middle' });
    });
    // brackets
    const vtxt = (t, cy, col) => s.addText(t, { x: 0.55 - 1.1, y: cy - 0.11, w: 2.2, h: 0.22, fontFace: F.semi, fontSize: 8, color: col, charSpacing: 1.5, align: 'center', valign: 'middle', margin: 0, rotate: 270 });
    vline(s, 0.88, y0, 3 * pitch + ph, C.peri, 2); vtxt('ON THE DEVICE', y0 + (3 * pitch + ph) / 2, C.peri);
    vline(s, 0.88, y0 + 4 * pitch, 2 * pitch + ph, C.teal, 2); vtxt('SUPABASE CLOUD', y0 + 4 * pitch + (2 * pitch + ph) / 2, C.teal);
    // right column
    const rx = 8.6, rw = 4.2;
    const blocks = [
      ['WHY FLUTTER', 'One Dart codebase for Android and iOS, a custom design system, and shared packages reused by the three web dashboards.'],
      ['WHY SUPABASE', 'PostgreSQL with Row Level Security and SQL functions, plus ready Auth and Realtime. Relational data suits registrations and seats.'],
      ['WHERE RULES RUN', 'Seat counts, registration checks and status changes run in PostgreSQL functions. The app never writes status columns.'],
    ];
    blocks.forEach((b, i) => {
      const y = 1.75 + i * 1.6;
      hline(s, rx, y, rw, C.panelLine);
      T(s, b[0], { x: rx, y: y + 0.15, w: rw, h: 0.22, size: 9.5, color: C.teal, font: F.semi, spacing: 2 });
      T(s, b[1], { x: rx, y: y + 0.45, w: rw, h: 1.0, size: 12.5, color: i === 2 ? C.white : C.mutedDark, line: 1.1 });
    });
    T(s, 'Pattern name taken from ADR-001; not Clean Architecture or BLoC.', { x: 8.6, y: 6.58, w: 4.2, h: 0.4, size: 9.5, color: C.mutedDark, italic: true });
    chrome(s, 7, true); addNotes(s, 6);
  }

  // =============================================================== 08 DATABASE (light)
  {
    const s = pptx.addSlide(); L.bg(s, false);
    eyebrow(s, 'Database design', 0.8, 0.5, false);
    T(s, 'A relational model that keeps classes, seats and students consistent.', { x: 0.8, y: 0.85, w: 11.8, h: 0.6, size: 26, color: C.midnight, font: F.semi });
    const BH = 0.75;
    const box = (x, y, w, name, cols, group) => {
      const col = { users: C.periDeep, teach: C.tealDeep, center: C.tealDeep, class: C.midnight, reg: C.periDeep, book: C.periDeep }[group];
      rect(s, x, y, w, BH, C.white, { round: 0.06, line: col, lw: 1.25 });
      T(s, name, { x: x + 0.12, y: y + 0.07, w: w - 0.2, h: 0.26, size: 11.5, color: col, font: F.mono });
      T(s, cols, { x: x + 0.12, y: y + 0.38, w: w - 0.2, h: 0.35, size: 8.5, color: C.slate, line: 0.95 });
    };
    const A = 0.6, B = 2.9, Cx = 5.3, D = 7.8, bw = 1.9, aw = 1.9;
    const r1 = 1.8, r2 = 3.0, r3 = 4.2, r4 = 5.4;
    const mid = (r) => r + BH / 2;
    box(A, 3.4, aw, 'student_profiles', 'id = auth.users(id)\narea, system, grade', 'users');
    box(B, r1, bw, 'registrations', 'student_id, center_id\nacademic_year_id, status', 'reg');
    box(B, r4, bw, 'bookings', 'student_id, period_id\nstatus, hold_ends_at', 'book');
    box(Cx, r1, bw, 'centers', 'id, name, status', 'center');
    box(Cx, r2, bw, 'branches', 'center_id, area_id', 'center');
    box(Cx, r3, bw, 'offerings', 'teacher_id, branch_id\nsubject_id (a class)', 'class');
    box(Cx, r4, bw, 'booking_periods', 'offering_id, quota\nprice, join_deadline', 'class');
    box(D, r1, bw, 'teacher_center_\naffiliations', '', 'teach');
    box(D, r3, bw, 'teachers', 'id, main_subject_id', 'teach');
    box(D, r4, bw, 'period_sessions', 'period_id, date,\nstart_time, end_time', 'class');
    const ln = C.slate, lw = 1.25;
    const lab = (t, x, y) => T(s, t, { x, y, w: 0.22, h: 0.18, size: 8.5, color: C.tealDeep, font: F.semi });
    const H1 = (y, x1, x2, leftLab, rightLab) => { hline(s, x1, y, x2 - x1, ln, lw); lab(leftLab, x1 + 0.04, y - 0.21); lab(rightLab, x2 - 0.18, y - 0.21); };
    const V1 = (x, y1, y2, topLab, botLab) => { vline(s, x, y1, y2 - y1, ln, lw); lab(topLab, x + 0.06, y1 + 0.02); lab(botLab, x + 0.06, y2 - 0.2); };
    // student bus
    const busX = 2.72;
    vline(s, busX, mid(r1), mid(r4) - mid(r1), ln, lw);
    hline(s, A + aw, mid(3.4), busX - A - aw, ln, lw);
    hline(s, busX, mid(r1), B - busX, ln, lw); hline(s, busX, mid(r4), B - busX, ln, lw);
    lab('1', A + aw + 0.08, mid(3.4) - 0.21);
    lab('N', busX + 0.02, mid(r1) - 0.21); lab('N', busX + 0.02, mid(r4) - 0.21);
    // registrations N - 1 centers ; bookings N - 1 periods
    H1(mid(r1), B + bw, Cx, 'N', '1');
    H1(mid(r4), B + bw, Cx, 'N', '1');
    // centers 1-N branches 1-N offerings 1-N periods
    V1(Cx + bw / 2, r1 + BH, r2, '1', 'N');
    V1(Cx + bw / 2, r2 + BH, r3, '1', 'N');
    V1(Cx + bw / 2, r3 + BH, r4, '1', 'N');
    // offerings N - 1 teachers
    H1(mid(r3), Cx + bw, D, 'N', '1');
    // periods 1 - N sessions
    H1(mid(r4), Cx + bw, D, '1', 'N');
    // centers 1 - N affiliations ; teachers 1 - N affiliations
    H1(mid(r1), Cx + bw, D, '1', 'N');
    V1(D + bw / 2, r1 + BH, r3, 'N', '1');
    // reference group
    rect(s, 0.6, 5.0, aw, 1.35, null, { round: 0.06, line: C.slate, lw: 0.75, dash: 'dash' });
    T(s, 'REFERENCE DATA', { x: 0.72, y: 5.07, w: 1.7, h: 0.2, size: 8.5, color: C.slate, font: F.semi, spacing: 1.5 });
    T(s, 'areas\neducation_systems\nacademic_tracks\ngrades · subjects', { x: 0.72, y: 5.32, w: 1.75, h: 0.95, size: 8.5, color: C.slate, font: F.mono, line: 1.0 });
    T(s, 'N = many  ·  1 = one', { x: 0.6, y: 6.55, w: 2.5, h: 0.2, size: 9, color: C.tealDeep, font: F.semi });
    // right panel
    const px = 10.15, pwid = 2.6;
    T(s, 'INTEGRITY, IN THE DATABASE', { x: px, y: 1.85, w: pwid, h: 0.22, size: 9, color: C.tealDeep, font: F.semi, spacing: 1.5 });
    const rules = [
      'Primary and foreign keys on every link',
      'teachers ↔ centers: many-to-many, through teacher_center_affiliations',
      'One active registration per student, center and year (unique index)',
      'One live booking per student and period (unique index)',
      'status limited by CHECK constraints',
      'Deleting a center cascades to its branches and classes',
    ];
    rules.forEach((r, i) => { dot(s, px + 0.05, 2.4 + i * 0.66 + 0.1, 0.04, C.tealDeep); T(s, r, { x: px + 0.2, y: 2.32 + i * 0.66, w: pwid - 0.2, h: 0.62, size: 10, color: C.ink, line: 1.0 }); });
    T(s, '59 tables on the hosted project, Row Level Security on each. Simplified view; full diagram in the appendix.', { x: px, y: 6.3, w: pwid, h: 0.6, size: 9, color: C.slate, line: 1.05, italic: true });
    chrome(s, 8, false); addNotes(s, 7);
  }

  // =============================================================== 09 BOOKING ENGINE (dark)
  {
    const s = pptx.addSlide(); L.bg(s, true);
    eyebrow(s, 'Registration and booking engine', 0.8, 0.5, true);
    T(s, 'The server decides who gets the seat.', { x: 0.8, y: 0.85, w: 8, h: 0.6, size: 30, color: C.white, font: F.semi });
    // lifelines
    const lx = [1.35, 3.35, 5.45, 7.45]; const names = ['Flutter app', 'Supabase API', 'request_booking()', 'Tables'];
    const top = 1.7, bot = 5.95;
    names.forEach((n, i) => {
      rect(s, lx[i] - 0.85, top, 1.7, 0.42, C.panel, { round: 0.06, line: i === 0 ? C.peri : C.teal });
      T(s, n, { x: lx[i] - 0.85, y: top, w: 1.7, h: 0.42, size: i === 2 ? 10.5 : 11.5, color: C.white, font: i === 2 ? F.mono : F.semi, align: 'center', valign: 'middle' });
      vline(s, lx[i], top + 0.42, bot - top - 0.42, C.panelLine, 1, 'dash');
    });
    const msg = (y, a, b, label, dashed, color) => {
      arrow(s, lx[a] + (b > a ? 0.04 : -0.04), y, lx[b] + (b > a ? -0.04 : 0.04), y, color || C.teal, 1.5, dashed ? 'dash' : undefined);
      const x1 = Math.min(lx[a], lx[b]), w = Math.abs(lx[b] - lx[a]);
      T(s, label, { x: x1 + 0.05, y: y - 0.3, w: w - 0.1, h: 0.28, size: 9.5, color: C.white, align: 'center', valign: 'bottom', line: 0.95 });
    };
    msg(2.75, 0, 1, '1 rpc(period, key)', false);
    msg(3.25, 1, 2, '2 as signed-in student', false);
    msg(3.75, 2, 3, '3 lock period row', false);
    // self check
    rect(s, lx[2] - 0.0, 4.05, 1.95, 0.62, C.panel, { round: 0.05, line: C.peri });
    T(s, '4 replay · registered · duplicate · overlap · seats left?', { x: lx[2] + 0.05, y: 4.05, w: 1.85, h: 0.62, size: 9, color: C.white, valign: 'middle', line: 0.95 });
    msg(5.1, 2, 3, '5 insert pending hold', false);
    msg(5.65, 2, 0, '6 { outcome, reason }', true, C.peri);
    T(s, '7 The app shows "Awaiting confirmation" or the refusal reason.', { x: 0.45, y: 6.1, w: 7.6, h: 0.3, size: 10.5, color: C.white, line: 1.0 });
    T(s, 'Later: center staff call decide_booking, which re-checks the seat before confirming.', { x: 0.45, y: 6.45, w: 7.9, h: 0.3, size: 10, color: C.mutedDark, italic: true });
    // right: last seat
    const rx = 9.0;
    T(s, 'TWO STUDENTS, ONE LAST SEAT', { x: rx, y: 1.75, w: 3.8, h: 0.22, size: 9.5, color: C.teal, font: F.semi, spacing: 2 });
    const lane = (x, label, rows, col) => {
      T(s, label, { x, y: 2.15, w: 1.8, h: 0.28, size: 12, color: col, font: F.semi });
      rows.forEach((r, i) => {
        rect(s, x, 2.55 + i * 0.68, 1.8, 0.56, C.panel, { round: 0.05, line: C.panelLine });
        T(s, r, { x: x + 0.08, y: 2.55 + i * 0.68, w: 1.64, h: 0.56, size: 9.5, color: C.white, valign: 'middle', line: 0.95 });
      });
    };
    lane(rx, 'Student A', ['Takes the lock', 'Seats left: 1 → inserts hold', 'Commits: requested'], C.teal);
    lane(rx + 2.0, 'Student B', ['Waits for the lock', 'Sees seats left: 0', 'Refused: no_seats'], C.peri);
    T(s, 'Same moment, one winner. The check and the insert are never split between app and server.', { x: rx, y: 4.7, w: 3.8, h: 0.55, size: 10.5, color: C.mutedDark, line: 1.05 });
    // client vs server
    hline(s, rx, 5.4, 3.8, C.panelLine);
    T(s, 'CLIENT', { x: rx, y: 5.5, w: 1.8, h: 0.2, size: 9, color: C.peri, font: F.semi, spacing: 2 });
    T(s, 'Shows availability, disables buttons. Convenience only.', { x: rx, y: 5.75, w: 1.8, h: 0.85, size: 10, color: C.mutedDark, line: 1.0 });
    T(s, 'SERVER', { x: rx + 2.0, y: 5.5, w: 1.8, h: 0.2, size: 9, color: C.teal, font: F.semi, spacing: 2 });
    T(s, 'Row lock, unique indexes, idempotency, expiry at read time. No client writes.', { x: rx + 2.0, y: 5.75, w: 1.8, h: 0.95, size: 10, color: C.white, line: 1.0 });
    chrome(s, 9, true); addNotes(s, 8);
  }

  // =============================================================== 10 SECURITY, TESTING, CHALLENGES (light)
  {
    const s = pptx.addSlide(); L.bg(s, false);
    eyebrow(s, 'Security, testing and engineering challenges', 0.8, 0.5, false);
    T(s, 'Enforced in the database, proven by tests.', { x: 0.8, y: 0.85, w: 10, h: 0.6, size: 30, color: C.midnight, font: F.semi });
    const colw = 3.8, cx = [0.8, 4.85, 8.9];
    const head = (i, t) => { T(s, t, { x: cx[i], y: 1.75, w: colw, h: 0.22, size: 9.5, color: C.tealDeep, font: F.semi, spacing: 2 }); hline(s, cx[i], 2.05, colw, C.midnight, 1.25); };
    head(0, 'SECURITY'); head(1, 'TESTING'); head(2, 'THREE CHALLENGES');
    const sec = [['key', 'Supabase Authentication', 'Session kept in the device secure store'], ['shield', 'Row Level Security', 'On every table; students read only their own'], ['users', 'Role grants', 'Center, teacher, admin: scoped, server-checked'], ['lock', 'Database permissions', 'Clients cannot write booking or status columns'], ['code', 'Server-side validation', 'Rules inside PostgreSQL functions'], ['eye', 'Audited operations', 'Append-only history of status changes']];
    for (let i = 0; i < sec.length; i++) {
      const y = 2.2 + i * 0.74;
      await addIcon(s, sec[i][0], cx[0], y + 0.02, 0.3, C.periDeep);
      T(s, sec[i][1], { x: cx[0] + 0.45, y, w: 3.3, h: 0.28, size: 12, color: C.midnight, font: F.semi });
      T(s, sec[i][2], { x: cx[0] + 0.45, y: y + 0.3, w: 3.3, h: 0.4, size: 10, color: C.slate, line: 1.0 });
    }
    const tests = [
      ['2,339', 'passed', 'App, 3 dashboards, shared kit: unit, widget, journey (65 skipped, 0 failed)'],
      ['36', 'SQL test files', 'Database suites: rules, RLS, security (in the repository)'],
      ['12 : 3', 'race test', 'Recorded: 3 booked, 9 refused (12 real connections, 3 seats)'],
      ['0', 'analyzer issues', 'flutter analyze, student app (9 Dec 2026)'],
      ['Manual', 'emulator', 'Checklists; some still pending (stated openly)'],
    ];
    tests.forEach((t, i) => {
      const y = 2.2 + i * 0.88;
      T(s, t[0], { x: cx[1], y, w: 1.4, h: 0.4, size: t[0].length > 5 ? 17 : 21, color: C.midnight, font: F.semi, valign: 'middle' });
      T(s, t[1], { x: cx[1], y: y + 0.38, w: 1.4, h: 0.24, size: 9.5, color: C.slate, font: F.semi });
      T(s, t[2], { x: cx[1] + 1.45, y, w: 2.4, h: 0.7, size: 10.5, color: C.ink, line: 1.05, valign: 'middle' });
    });
    const ch = [
      ['Overbooking', 'Two students, one last seat', 'Row lock per period + unique indexes + idempotency key', 'Recorded: 3 booked, 9 refused; a no-lock control run is built to lose'],
      ['Expired holds', 'A pending hold must not block seats forever', 'Expiry is evaluated when read, not by a job', 'Expired shows as Expired; seats free immediately'],
      ['Server-side gate', 'Review found annual registration open on the server (bookings were gated)', 'Migration 39 closes it in the database', 'Verified closed on the hosted project'],
    ];
    ch.forEach((c, i) => {
      const y = 2.2 + i * 1.55;
      T(s, c[0], { x: cx[2], y, w: colw, h: 0.28, size: 13, color: C.midnight, font: F.semi });
      [['Problem', c[1]], ['Decision', c[2]], ['Result', c[3]]].forEach((r, j) => {
        T(s, r[0].toUpperCase(), { x: cx[2], y: y + 0.32 + j * 0.37, w: 0.85, h: 0.2, size: 7.5, color: C.tealDeep, font: F.semi, spacing: 1 });
        T(s, r[1], { x: cx[2] + 0.88, y: y + 0.3 + j * 0.37, w: 2.9, h: 0.4, size: 9, color: C.ink, line: 0.95 });
      });
    });
    chrome(s, 10, false); addNotes(s, 9);
  }

  // =============================================================== 11 ROADMAP (light)
  {
    const s = pptx.addSlide(); L.bg(s, false);
    eyebrow(s, 'Development roadmap and deployment', 0.8, 0.5, false);
    T(s, 'Built and tested; the public launch is still ahead.', { x: 0.8, y: 0.85, w: 11, h: 0.6, size: 30, color: C.midnight, font: F.semi });
    const ph = [
      ['01', 'Discovery &\nplanning', 'PRD and development plan', 'Done'],
      ['02', 'System & UI/UX\ndesign', 'ADRs, design system, screen specs', 'Done'],
      ['03', 'Mobile\ndevelopment', 'Student app and 3 web dashboards', 'Done'],
      ['04', 'Backend\nintegration', 'Hosted dev project, 54 migrations', 'Done'],
      ['05', 'Testing &\nrefinement', 'Automated suites run; manual checks pending', 'In progress'],
      ['06', 'Production\nlaunch', 'No production project or store release yet', 'Planned'],
    ];
    const px0 = 0.9, pw = 1.95;
    hline(s, px0 + 0.2, 2.35, 5 * (pw + 0.07), C.line, 2);
    ph.forEach((p, i) => {
      const x = px0 + i * (pw + 0.07 + 0.0);
      const st = p[3]; const col = st === 'Done' ? C.tealDeep : st === 'In progress' ? C.periDeep : C.amber;
      if (st === 'Planned') s.addShape('ellipse', { x: x + 0.08, y: 2.2, w: 0.3, h: 0.3, fill: { color: C.off }, line: { color: col, width: 1.5, dashType: 'dash' } });
      else dot(s, x + 0.23, 2.35, 0.15, col);
      T(s, 'PHASE ' + p[0], { x, y: 2.65, w: pw, h: 0.2, size: 8.5, color: col, font: F.semi, spacing: 1.5 });
      T(s, p[1], { x, y: 2.9, w: pw - 0.1, h: 0.62, size: 14, color: C.midnight, font: F.semi, line: 0.95 });
      T(s, p[2], { x, y: 3.6, w: pw - 0.15, h: 0.62, size: 10, color: C.slate, line: 1.05 });
      pill(s, st, x, 4.3, st === 'In progress' ? 1.1 : 0.85, 0.28, { line: col, lw: 1, color: col, size: 9, fill: C.off });
    });
    // deployment
    hline(s, 0.8, 4.95, 11.8, C.line, 1);
    T(s, 'HOSTED NOW (DEVELOPMENT)', { x: 0.8, y: 5.05, w: 4, h: 0.22, size: 9.5, color: C.tealDeep, font: F.semi, spacing: 2 });
    const chain = (y, items, col, dashed) => {
      let x = 0.8;
      items.forEach((t, i) => {
        const w = 0.5 + t.length * 0.09;
        rect(s, x, y, w, 0.5, dashed ? C.off : C.white, { round: 0.06, line: col, lw: 1.25, dash: dashed ? 'dash' : undefined });
        T(s, t, { x, y, w, h: 0.5, size: 11.5, color: C.ink, font: F.semi, align: 'center', valign: 'middle' });
        x += w;
        if (i < items.length - 1) { arrow(s, x + 0.05, y + 0.25, x + 0.35, y + 0.25, col, 1.5); x += 0.4; }
      });
    };
    chain(5.33, ['Mobile app', 'Supabase Cloud', 'PostgreSQL'], C.tealDeep, false);
    T(s, 'PLANNED RELEASE (NOT YET)', { x: 0.8, y: 5.98, w: 4, h: 0.22, size: 9.5, color: C.amber, font: F.semi, spacing: 2 });
    chain(6.26, ['Flutter app', 'Google Play Store', 'Apple App Store'], C.amber, true);
    // future
    rect(s, 8.4, 5.1, 4.2, 1.85, C.white, { round: 0.08, line: C.line });
    T(s, 'FUTURE OPPORTUNITIES (NOT BUILT)', { x: 8.6, y: 5.22, w: 3.9, h: 0.22, size: 9, color: C.slate, font: F.semi, spacing: 1.5 });
    ['Educational materials marketplace', 'Expanded center coverage', 'Broader teacher onboarding', 'Further booking experience improvements'].forEach((t, i) => {
      T(s, '◇  ' + t, { x: 8.6, y: 5.55 + i * 0.33, w: 3.9, h: 0.3, size: 11, color: C.ink });
    });
    chrome(s, 11, false); addNotes(s, 10);
  }

  // =============================================================== 12 CONCLUSION (dark)
  {
    const s = pptx.addSlide(); L.bg(s, true);
    s.addShape('ellipse', { x: 7.9, y: 0.3, w: 6.8, h: 6.8, fill: { type: 'none' }, line: { color: C.panelLine, width: 1 } });
    phone(s, S.s15_booking_confirmed, 10.2, 1.9, 5.4, { dark: true });
    phone(s, S.s13_schedule, 8.1, 1.15, 6.2, { dark: true });
    const lw = 0.5 * logoH.w / logoH.h;
    s.addImage({ path: LOGO.hWhite, x: 0.8, y: 0.7, w: lw, h: 0.5 });
    eyebrow(s, 'Conclusion', 0.8, 1.85, true);
    TR(s, [
      { text: 'Discover', options: { breakLine: true } }, { text: 'Book', options: { breakLine: true } }, { text: 'Organize', options: {} }, { text: '.', options: { color: C.teal } },
    ], { x: 0.8, y: 2.25, w: 6.5, h: 2.6, size: 54, color: C.white, font: F.semi, line: 0.95 });
    T(s, 'Thanawia brings educational discovery, class booking, and academic organization together in one mobile experience.', { x: 0.8, y: 5.0, w: 5.9, h: 1.0, size: 17, color: C.mutedDark, line: 1.1 });
    pill(s, 'Live demo', 0.8, 6.2, 1.7, 0.5, { fill: C.teal, color: C.midnight, size: 13 });
    pill(s, 'Questions & discussion', 2.65, 6.2, 2.7, 0.5, { line: C.peri, lw: 1.25, color: C.white, size: 13 });
    chrome(s, 12, true, 'Thanawia  ·  Yousef Ehab Disoki  ·  DEPI'); addNotes(s, 11);
  }

  const out = path.join(L.ROOT, 'Thanawia_DEPI_Final_Presentation.pptx');
  await pptx.writeFile({ fileName: out });
  console.log('wrote', out);
}
build().catch((e) => { console.error(e); process.exit(1); });
