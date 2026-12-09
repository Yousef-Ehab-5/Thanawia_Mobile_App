/// English sentences for the reason codes of migrations 44 to 49, shared by
/// the three dashboards.
String independenceMessage(String reason) => switch (reason) {
  'update_needed' =>
    'This needs a database update that has not been applied yet.',
  'offline' => 'Could not reach Thanawia. Check the connection and try again.',
  'not_found' =>
    'This is not available. It may have changed, or your access ended.',
  'mfa_required' =>
    'Two-step verification is needed. Sign out and sign in again.',
  'owner_only' => 'Only a platform owner can do this.',
  'confirmation_required' =>
    'Type OPEN REAL BOOKINGS exactly to switch real bookings on.',
  'no_change' => 'It is already set that way.',
  'reason_required' => 'Write a reason.',
  'not_yourself' => 'You cannot do this to your own account.',
  'already_archived' => 'This profile is already archived.',
  'not_archived' => 'This profile is not archived.',
  'has_dependencies' =>
    'This profile has history, so it cannot be deleted. Keep it archived.',
  'name_mismatch' => 'The name typed does not match.',
  'invalid_details' => 'Check the details: a value is too long or not allowed.',
  'invalid_kind' => 'Choose one of the listed link types.',
  'invalid_platform' => 'Choose one of the listed platforms.',
  'platform_mismatch' =>
    'That address is not on the website of the platform you chose. Check the '
        'address, or choose your own platform or Other.',
  'label_required' => 'Give the link a short name (up to 60 characters).',
  'invalid_link' =>
    'This address is not accepted. Use an https address on the platform\'s own '
        'website, or an Egyptian mobile number for WhatsApp.',
  'teacher_not_verified' => 'Thanawia has not verified this teacher yet.',
  'teacher_suspended' => 'This teacher is suspended.',
  'teacher_archived' => 'This teacher profile is archived.',
  'invalid_arrangement' =>
    'An online class is taught online. Check the class type and delivery.',
  'invalid_title' => 'Enter a title of 3 to 120 characters.',
  'invalid_form' => 'Check the form: one of the values was not accepted.',
  'subject_not_approved' =>
    'Thanawia has not approved this subject for the teacher.',
  'invalid_system' => 'Choose an education system.',
  'invalid_grades' || 'grades_required' => 'Choose the grades.',
  'invalid_year' => 'Choose the academic year.',
  'invalid_track_scope' ||
  'tracks_required' ||
  'invalid_tracks' ||
  'tracks_not_applicable' => 'Check the tracks for these grades.',
  'invalid_subject' || 'subject_not_in_tracks' =>
    'This subject is not taught for the chosen grades and tracks.',
  'invalid_price' => 'Enter a price in EGP.',
  'invalid_capacity' => 'Enter a capacity from 1 to 1000.',
  'invalid_dates' => 'Check the dates.',
  'group_name_required' => 'Name the private group (2 to 80 characters).',
  'venue_required' =>
    'In-person and hybrid classes need an area and a teaching venue.',
  'platform_required' => 'Name the online platform.',
  'payment_instructions_required' =>
    'Explain how students pay you directly (Thanawia takes no payment).',
  'times_missing' => 'Add at least one weekly time.',
  'invalid_times' => 'Check the times: each end must be after its start.',
  'times_overlap' => 'Two of these times overlap.',
  'teacher_busy' => 'The teacher already has a class at one of these times.',
  'capacity_below_used' =>
    'More seats are already taken than the new capacity.',
  'not_a_draft' => 'Only a draft, or a class sent back, can be submitted.',
  'not_approved' => 'Thanawia has to approve this class first.',
  'not_submitted' => 'This class is not waiting for review.',
  'not_affiliated' => 'You are not an active teacher of this center.',
  'too_many_pending' => 'Too many proposals are waiting. Withdraw some first.',
  'not_pending' => 'This was already decided.',
  'not_eligible' => 'This class is not eligible yet. See the list of reasons.',
  'invalid_quota' => 'Seats cannot be more than the class capacity.',
  'quota_below_used' => 'More seats are already taken than this.',
  'dates_fixed' => 'The dates of a period cannot change after it is created.',
  'class_changed_since' =>
    'The class changed after this was proposed. Ask for a new proposal.',
  'branch_committed' =>
    'Students hold seats here, so the branch cannot change.',
  'classification_committed' =>
    'Students hold seats here, so the subject, system, year, tracks and booked '
        'grades cannot change.',
  'delivery_committed' =>
    'Students hold seats here, so the way the class is taught cannot change.',
  'location_committed' =>
    'Students hold seats here, so where the lectures are held (area, address '
        'or map position) cannot change.',
  'teacher_committed' =>
    'Students hold seats with this teacher, so the teacher cannot change.',
  'content_committed' =>
    'Students have asked for this class, so what Thanawia reviewed cannot '
        'change (only the number of seats). Create a new class for other '
        'details.',
  'center_suspended' =>
    'Thanawia has suspended this center, so its listing cannot change.',
  'payment_terms_committed' =>
    'Students hold seats here, so the payment instructions cannot change.',
  'terms_committed' =>
    'Students hold seats here, so what they signed up for (a month or a course, '
        'and whether a registration is needed) cannot change.',
  'cancel_terms_committed' =>
    'Students hold seats, so the cancellation notice cannot be made longer. A '
        'shorter one is allowed.',
  'times_committed' =>
    'Students booked these weekly times. Move a single lecture instead, or '
        'wait until the booked period ends.',
  'dates_committed' => 'Booked lectures or history fall outside these dates.',
  'price_committed' =>
    'A student holds a seat or has paid, so this period\'s price cannot change.',
  'no_sessions' => 'No lecture falls between these dates.',
  'expired' => 'The request expired.',
  'no_seats' => 'No seat is left.',
  'not_authorized' =>
    'Bookings for this class are closed, so it cannot be confirmed.',
  'invalid_details_dates' ||
  'invalid_action' => 'This change is not available.',
  'invalid_transition' => 'The class is already in that state.',
  'invalid_agreement' => 'Check the agreement reference and dates.',
  'agreement_exists' => 'There is already an active agreement.',
  'demo_teacher' => 'A fictional demo teacher has no agreement.',
  'not_active' => 'This agreement is not active.',
  _ => 'This did not work. Try again.',
};

/// Why a class takes no booking (and what would change that).
String bookingBlockLabel(String code) => switch (code) {
  'class_not_published' => 'The class is not published',
  'teacher_not_published' => 'The teacher profile is not published',
  'teacher_not_verified' => 'The teacher is not verified',
  'teacher_suspended' => 'The teacher is suspended',
  'teacher_archived' => 'The teacher profile is archived',
  'class_not_approved' => 'The independent class has not passed review',
  'center_not_verified' => 'The center is not verified',
  'center_suspended' => 'The center is suspended',
  'no_agreement_in_effect' => 'No written agreement is in effect',
  'real_bookings_not_open' => 'The platform-wide booking switch is off',
  'no_center' => 'The class has neither a center nor independent details',
  'class_paused' => 'Booking is paused for this class',
  'class_closed' => 'Booking is not opened for this class',
  _ => code,
};

String teacherDeleteBlocker(String code) => switch (code) {
  'not_archived' => 'Archive the profile first',
  'has_classes' => 'It has classes (and their bookings and records)',
  'has_center_history' => 'It has a history with centers',
  'has_access_history' => 'An account was given access to it',
  'has_agreement' => 'A written agreement was recorded',
  _ => code,
};

String teacherLinkKind(String kind) => switch (kind) {
  'lms' => 'Learning platform',
  'website' => 'Website',
  'facebook' => 'Facebook',
  'instagram' => 'Instagram',
  'youtube' => 'YouTube',
  'tiktok' => 'TikTok',
  'whatsapp' => 'Professional WhatsApp',
  'telegram' => 'Telegram',
  _ => 'Other link',
};

const teacherLinkKinds = [
  'lms',
  'website',
  'facebook',
  'instagram',
  'youtube',
  'tiktok',
  'whatsapp',
  'telegram',
  'other',
];

/// The platforms a learning-platform link can be (migration 54). The empty
/// value leaves it to the student app to recognise the address.
const learningPlatforms = <String, String>{
  '': 'Recognise from the address',
  'google_classroom': 'Google Classroom',
  'moodle': 'Moodle',
  'microsoft_teams': 'Microsoft Teams',
  'zoom': 'Zoom',
  'own_platform': "Teacher's own platform",
  'other': 'Other',
};

/// The platform to send with a link, if any. Nothing is sent when none was
/// chosen and none was stored, so the call stays the one every server knows.
Map<String, Object?> platformParam({
  required String kind,
  required String? chosen,
  required Object? stored,
}) => kind == 'lms' && ((chosen ?? '').isNotEmpty || stored != null)
    ? {'p_platform': chosen ?? ''}
    : const {};

String deliveryModeLabel(String? mode) => switch (mode) {
  'online' => 'Online',
  'hybrid' => 'Hybrid',
  'in_person' => 'In person',
  _ => 'Not stated',
};

String hostingLabel(String? hosting) => switch (hosting) {
  'private_group' => 'Private group',
  'online' => 'Independent online',
  _ => 'Center class',
};

String reviewStatusLabel(String? status) => switch (status) {
  'draft' => 'Draft',
  'submitted' => 'Waiting for review',
  'approved' => 'Approved',
  'changes_requested' => 'Changes requested',
  _ => 'No review needed',
};

/// What to call a proposed class: its title, or for a class that never had one
/// its group name or subject.
String proposalName(Map<Object?, Object?> proposal) {
  final data = proposal['data'] as Map<Object?, Object?>?;
  final before = proposal['before'] as Map<Object?, Object?>?;
  for (final value in [
    data?['title'],
    before?['group_label'],
    proposal['subject'],
  ]) {
    if (value is String && value.trim().isNotEmpty) return value;
  }
  return 'Class';
}
