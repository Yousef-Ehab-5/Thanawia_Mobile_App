/// Everything a class needs before a student can ask for a seat, in the order to
/// do it, with where to fix what is missing. It reads the answer of
/// admin_class_booking and decides nothing: the server enforces every rule.
library;

/// One condition. [fix] is null when it is met.
final class BookingCheck {
  const BookingCheck(this.title, {this.fix});

  final String title;
  final String? fix;

  bool get done => fix == null;
}

List<BookingCheck> bookingChecklist(Map<String, Object?> d) {
  final reasons = {
    for (final r in d['eligibility_reasons'] as List<Object?>? ?? const []) r,
  };
  final isDemo = d['is_demo'] == true;
  final isCenter = d['center'] != null;
  final platformOff = reasons.contains('real_bookings_not_open');
  final teacher = d['teacher'] ?? 'the teacher';
  final center = d['center'] ?? 'the center';
  // Where the organizer works on this class.
  final classPlace = isCenter
      ? 'Center Dashboard (account of $center) › Classes › this class'
      : 'Teacher Dashboard (account of $teacher) › My classes › this class';
  final teacherPlace = 'Admin Dashboard › Teachers › $teacher';
  final centerPlace = 'Admin Dashboard › Centers › $center';

  /// The sentences for those of [codes] that block, or null when none does.
  String? missing(Map<String, String> codes) {
    final lines = [
      for (final MapEntry(key: code, value: line) in codes.entries)
        if (reasons.contains(code)) line,
    ];
    return lines.isEmpty ? null : lines.join(' ');
  }

  String? agreementFix() {
    if (!reasons.contains('no_agreement_in_effect')) return null;
    final agreement = (d['agreement'] as Map?)?.cast<String, Object?>();
    if (agreement != null) {
      return 'Agreement ${agreement['reference']} is recorded but not in effect '
          'today (it starts on ${agreement['effective_from']}'
          '${agreement['effective_until'] == null ? '' : ' and ends on ${agreement['effective_until']}'}).';
    }
    return '${isCenter ? centerPlace : teacherPlace} › Record a signed '
        'agreement. Record it only if the signed agreement exists.';
  }

  final checks = <BookingCheck>[
    BookingCheck(
      'Class listed for students',
      fix: d['publication_status'] == 'published'
          ? null
          : isCenter
          ? '$classPlace › List for students.'
          : 'The teacher submits it; then Admin Dashboard › Classes › '
                'Independent classes waiting for review › Approve.',
    ),
    // A demo class is a simulation: none of the real conditions apply to it.
    if (!isDemo) ...[
      BookingCheck(
        'Teacher listed, verified and active',
        fix: missing({
          'teacher_archived':
              '$teacherPlace › Restore (unlisted), then List for students.',
          'teacher_suspended': '$teacherPlace › Reactivate.',
          'teacher_not_verified': '$teacherPlace › Verify.',
          'teacher_not_published': '$teacherPlace › List for students.',
        }),
      ),
      if (isCenter)
        BookingCheck(
          'Center verified and active',
          fix: missing({
            'no_center': 'The class has no center. Check its branch.',
            'center_suspended': '$centerPlace › Reactivate.',
            'center_not_verified': '$centerPlace › Verify.',
          }),
        )
      else
        BookingCheck(
          'Independent class approved',
          fix: missing({
            'class_not_approved':
                'The teacher submits it; then Admin Dashboard › Classes › '
                'Independent classes waiting for review › Approve.',
          }),
        ),
      BookingCheck('Written agreement in effect', fix: agreementFix()),
      BookingCheck(
        'Platform-wide booking switch on',
        fix: platformOff
            ? 'Admin Dashboard › Booking settings (platform owner only).'
            : null,
      ),
    ],
  ];

  // The next three come with migration 53; an earlier server does not say.
  final weekly = d['weekly_times'] as num?;
  if (weekly != null) {
    checks.add(
      BookingCheck(
        'Weekly lecture times',
        fix: weekly > 0 ? null : '$classPlace › Weekly times.',
      ),
    );
  }
  checks.add(_periodCheck(d, classPlace, isCenter));
  if (d['decider_account'] case final bool hasDecider) {
    checks.add(
      BookingCheck(
        'Someone can accept or decline requests',
        fix: hasDecider
            ? null
            : isCenter
            ? '$centerPlace › Invite an owner, and the owner accepts.'
            : '$teacherPlace › Invite the teacher\'s account.',
      ),
    );
  }
  final open = isCenter ? 'Open bookings' : 'Take requests';
  checks.add(
    BookingCheck(
      'Organizer takes requests',
      fix: d['organizer_enabled'] == true
          ? null
          : '$classPlace › ${isCenter ? open : 'Booking › Take requests when Thanawia allows it'}.'
                '${platformOff && !isDemo ? ' Possible only after the platform switch is on.' : ''}',
    ),
  );
  if (d['requires_registration'] == true && d['registration_open'] != true) {
    checks.add(
      BookingCheck(
        'Annual registration for new students',
        fix:
            'This class needs a confirmed annual registration, and registration '
            'is closed at $center, so a new student cannot request. It is '
            'controlled separately: $centerPlace › Annual registration. Or, if '
            'the center does not require it: $classPlace › Book without '
            'registration.',
      ),
    );
  }
  checks.add(
    BookingCheck(
      'Booking opened for this class by a platform owner',
      fix: switch (d['state']) {
        'open' => null,
        'paused' => 'Press Reopen below.',
        _ =>
          'Press Open booking below.'
              '${reasons.isEmpty ? '' : ' It is enabled once the conditions above it (listing, teacher, center, agreement, platform switch) are met.'}',
      },
    ),
  );
  return checks;
}

BookingCheck _periodCheck(
  Map<String, Object?> d,
  String classPlace,
  bool isCenter,
) {
  const title = 'A booking period students can join';
  final periods = [
    for (final p in d['periods'] as List<Object?>? ?? const [])
      (p! as Map).cast<String, Object?>(),
  ];
  if (periods.isEmpty) {
    return BookingCheck(
      title,
      fix:
          'No booking period yet. $classPlace › '
          '${isCenter ? 'New period' : 'Booking › Add a booking period'} '
          '(dates, price and seats).',
    );
  }
  final notes = <String>[];
  for (final p in periods) {
    // Migration 53 names every problem of a period.
    final problems = [
      for (final code in p['problems'] as List<Object?>? ?? const [])
        periodProblem(code! as String),
    ];
    if (problems.isEmpty) return const BookingCheck(title);
    notes.add('${p['label']}: ${problems.join('; ')}.');
  }
  return BookingCheck(
    title,
    fix:
        '${notes.join(' ')} In $classPlace, '
        '${isCenter ? 'edit the period (Edit period and seats) or add a New period' : 'edit the period or add one under Booking'}.',
  );
}

String periodProblem(String code) => switch (code) {
  'ended' => 'it has ended or has no lectures',
  'closed_by_center' => 'it is set not to take bookings',
  'not_open_yet' => 'its opening date has not arrived',
  'joining_closed' => 'joining has closed (it has started)',
  'availability_not_confirmed' =>
    'seats were not confirmed in the last 14 days (save the period again)',
  'no_seats' => 'no seat is left',
  _ => code,
};
