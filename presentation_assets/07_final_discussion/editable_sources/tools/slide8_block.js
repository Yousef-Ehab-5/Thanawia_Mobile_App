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

