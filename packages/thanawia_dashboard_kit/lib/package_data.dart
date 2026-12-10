import 'package:thanawia_dashboard_kit/independence_words.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';

// Booking packages (migration 55) as the Center and Teacher dashboards see them:
// a single session, a month, a full term or a full year, priced either from the
// session price and the lectures actually included (calculated) or as a total
// the organizer chose (fixed). The server counts the lectures and the price; the
// dashboards only show a preview and send what the organizer typed.

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "Mon 14 Dec 2026".
String packageDate(DateTime d) =>
    '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]} ${d.year}';

/// `2026-12-14`, the form the database reads.
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// "EGP 450" or "EGP 450.50" from piasters.
String egp(int piasters) {
  final whole = piasters ~/ 100;
  final rest = piasters % 100;
  return rest == 0
      ? 'EGP $whole'
      : 'EGP $whole.${rest.toString().padLeft(2, '0')}';
}

/// Whole pounds, or pounds and piasters, typed by a person ("150", "150.5").
/// Null when it is not a price.
int? parsePounds(String text) {
  final t = text.trim().replaceAll(',', '');
  if (t.isEmpty) return null;
  final value = double.tryParse(t);
  if (value == null || value < 0 || value > 1000000) return null;
  return (value * 100).round();
}

/// The four booking types.
enum PackageKind {
  lecture('lecture', 'Single session', 'Single sessions'),
  month('month', 'Monthly package', 'Monthly packages'),
  term('term', 'Full term', 'Full term'),
  year('year', 'Full year', 'Full year');

  const PackageKind(this.code, this.label, this.heading);

  final String code;
  final String label;
  final String heading;

  /// A term and a year are tied to an academic year.
  bool get needsAcademicYear => this == term || this == year;

  static PackageKind of(String code) =>
      values.firstWhere((k) => k.code == code, orElse: () => month);
}

/// How a package's price was set.
enum PricingModel {
  calculated('calculated', 'Calculated from the sessions'),
  fixed('fixed', 'Fixed package price');

  const PricingModel(this.code, this.label);

  final String code;
  final String label;

  static PricingModel of(String? code) =>
      code == 'calculated' ? calculated : fixed;
}

final class PackageLecture {
  const PackageLecture(this.date, this.start, this.end);

  final DateTime date;
  final String start;
  final String end;

  String get text => '${packageDate(date)} · $start–$end';
}

Map<String, Object?> _map(Object? v) => (v! as Map).cast<String, Object?>();

List<PackageLecture> _lectures(Object? raw) => [
  for (final l in raw as List<Object?>? ?? const [])
    PackageLecture(
      DateTime.parse(_map(l)['date']! as String),
      _map(l)['start']! as String,
      _map(l)['end']! as String,
    ),
];

DateTime? _date(Object? v) => v == null ? null : DateTime.parse('$v');

/// One of a class's packages, as the server reports it.
final class PackageInfo {
  const PackageInfo({
    required this.id,
    required this.kind,
    required this.label,
    required this.startsOn,
    required this.endsOn,
    required this.opensOn,
    required this.closesOn,
    required this.pricingModel,
    required this.sessionPricePiasters,
    required this.pricePiasters,
    required this.sessionCount,
    required this.quota,
    required this.used,
    required this.seatsFree,
    required this.bookingsOpen,
    required this.availability,
    required this.problems,
    required this.priceLocked,
    required this.datesLocked,
    required this.classRateTotalPiasters,
    required this.academicYearId,
    required this.lectures,
  });

  factory PackageInfo.fromJson(Map<String, Object?> j) => PackageInfo(
    id: j['id']! as String,
    kind: PackageKind.of(j['kind'] as String? ?? 'month'),
    label: j['label'] as String? ?? '',
    startsOn: DateTime.parse(j['starts_on']! as String),
    endsOn: DateTime.parse(j['ends_on']! as String),
    opensOn: DateTime.parse(j['opens_on']! as String),
    closesOn: _date(j['closes_on']),
    pricingModel: PricingModel.of(j['pricing_model'] as String?),
    sessionPricePiasters: (j['session_price_piasters'] as num?)?.toInt(),
    pricePiasters: (j['price_piasters']! as num).toInt(),
    sessionCount: (j['session_count'] as num?)?.toInt() ?? 0,
    quota: (j['quota'] as num?)?.toInt() ?? 0,
    used: (j['used'] as num?)?.toInt() ?? 0,
    seatsFree: (j['seats_free'] as num?)?.toInt() ?? 0,
    bookingsOpen: j['bookings_open'] as bool? ?? true,
    availability: j['availability'] as String? ?? '',
    problems: [for (final p in j['problems'] as List<Object?>? ?? []) '$p'],
    priceLocked: j['price_locked'] == true,
    datesLocked: j['dates_locked'] == true,
    classRateTotalPiasters: (j['class_rate_total_piasters'] as num?)?.toInt(),
    academicYearId: j['academic_year_id'] as String?,
    lectures: _lectures(j['sessions']),
  );

  final String id;
  final PackageKind kind;
  final String label;
  final DateTime startsOn;
  final DateTime endsOn;
  final DateTime opensOn;
  final DateTime? closesOn;
  final PricingModel pricingModel;
  final int? sessionPricePiasters;
  final int pricePiasters;
  final int sessionCount;
  final int quota;
  final int used;
  final int seatsFree;
  final bool bookingsOpen;
  final String availability;
  final List<String> problems;

  /// A student holds a seat or has paid: the price cannot change.
  final bool priceLocked;

  /// Booked lectures or history exist: the dates cannot change.
  final bool datesLocked;
  final int? classRateTotalPiasters;
  final String? academicYearId;
  final List<PackageLecture> lectures;

  String get title => kind == PackageKind.lecture
      ? 'Single session · ${lectures.isEmpty ? packageDate(startsOn) : lectures.first.text}'
      : '$label · ${kind.label}';

  /// How the price came about, in one line.
  String get pricingLine => describePricing(
    model: pricingModel,
    sessionPricePiasters: sessionPricePiasters,
    totalPiasters: pricePiasters,
    sessionCount: sessionCount,
  );

  /// A fixed package that costs more or less than the class's own session rate
  /// times its lectures: not an error, but worth a second look.
  String? get rateNotice => rateDifferenceNotice(
    model: pricingModel,
    totalPiasters: pricePiasters,
    classRateTotalPiasters: classRateTotalPiasters,
    sessionCount: sessionCount,
  );
}

/// An academic year a term or a full-year package can belong to.
final class PackageYear {
  const PackageYear(this.id, this.label, this.startsOn, this.endsOn);

  final String id;
  final String label;
  final DateTime startsOn;
  final DateTime endsOn;
}

/// What the editor needs to know about the class.
final class PackageSetup {
  const PackageSetup({
    required this.capacity,
    required this.capacityFloor,
    required this.capacityFixedByClass,
    required this.classRatePiasters,
    required this.weeklyTimes,
    required this.years,
    required this.packages,
  });

  factory PackageSetup.fromJson(Map<String, Object?> j) => PackageSetup(
    capacity: (j['capacity'] as num?)?.toInt() ?? 0,
    capacityFloor: (j['capacity_floor'] as num?)?.toInt() ?? 0,
    capacityFixedByClass: j['capacity_fixed_by_class'] == true,
    classRatePiasters: (j['class_rate_piasters'] as num?)?.toInt(),
    weeklyTimes: (j['weekly_times'] as num?)?.toInt() ?? 0,
    years: [
      for (final y in j['academic_years'] as List<Object?>? ?? [])
        PackageYear(
          _map(y)['id']! as String,
          _map(y)['label']! as String,
          DateTime.parse(_map(y)['starts_on']! as String),
          DateTime.parse(_map(y)['ends_on']! as String),
        ),
    ],
    packages: [
      for (final p in j['packages'] as List<Object?>? ?? [])
        PackageInfo.fromJson(_map(p)),
    ],
  );

  /// Seats per lecture, shared by every package of the class.
  final int capacity;

  /// The most seats already taken at any one lecture: capacity cannot go lower.
  final int capacityFloor;

  /// An independent class: its capacity is the class's own, set with the class.
  final bool capacityFixedByClass;

  /// The class's price per session, when it is priced per session.
  final int? classRatePiasters;
  final int weeklyTimes;
  final List<PackageYear> years;
  final List<PackageInfo> packages;
}

/// What the organizer asks for.
final class PackageDraft {
  const PackageDraft({
    required this.kind,
    required this.label,
    required this.startsOn,
    required this.endsOn,
    required this.opensOn,
    required this.closesOn,
    required this.pricingModel,
    required this.sessionPricePiasters,
    required this.pricePiasters,
    required this.capacity,
    required this.bookingsOpen,
    required this.academicYearId,
  });

  final PackageKind kind;
  final String label;
  final DateTime startsOn;
  final DateTime endsOn;
  final DateTime opensOn;
  final DateTime? closesOn;
  final PricingModel pricingModel;
  final int? sessionPricePiasters;

  /// Only for a fixed package.
  final int? pricePiasters;
  final int? capacity;
  final bool bookingsOpen;
  final String? academicYearId;
}

/// The server's answer to "what would this package be?".
final class PackagePreview {
  const PackagePreview({
    required this.sessionCount,
    required this.packages,
    required this.totalPiasters,
    required this.listPricePiasters,
    required this.discountPiasters,
    required this.classRateTotalPiasters,
    required this.lectures,
    required this.model,
    required this.sessionPricePiasters,
  });

  factory PackagePreview.fromJson(Map<String, Object?> j) => PackagePreview(
    sessionCount: (j['session_count'] as num).toInt(),
    packages: (j['packages'] as num?)?.toInt() ?? 1,
    totalPiasters: (j['total_piasters'] as num).toInt(),
    listPricePiasters: (j['list_price_piasters'] as num?)?.toInt(),
    discountPiasters: (j['discount_piasters'] as num?)?.toInt() ?? 0,
    classRateTotalPiasters: (j['class_rate_total_piasters'] as num?)?.toInt(),
    lectures: _lectures(j['lectures']),
    model: PricingModel.of(j['pricing_model'] as String?),
    sessionPricePiasters: (j['session_price_piasters'] as num?)?.toInt(),
  );

  final int sessionCount;

  /// 1, or one per lecture for single sessions.
  final int packages;
  final int totalPiasters;
  final int? listPricePiasters;
  final int discountPiasters;
  final int? classRateTotalPiasters;
  final List<PackageLecture> lectures;
  final PricingModel model;
  final int? sessionPricePiasters;

  String get pricingLine => describePricing(
    model: model,
    sessionPricePiasters: sessionPricePiasters,
    totalPiasters: totalPiasters,
    sessionCount: sessionCount,
  );

  String? get rateNotice => rateDifferenceNotice(
    model: model,
    totalPiasters: totalPiasters,
    classRateTotalPiasters: classRateTotalPiasters,
    sessionCount: sessionCount,
  );
}

String _lecturesText(int n) => n == 1 ? '1 lecture' : '$n lectures';

/// "Calculated: EGP 150 × 3 lectures = EGP 450" /
/// "Fixed price: EGP 400 for 3 lectures (EGP 50 less than 3 × EGP 150)".
String describePricing({
  required PricingModel model,
  required int? sessionPricePiasters,
  required int totalPiasters,
  required int sessionCount,
}) {
  if (model == PricingModel.calculated && sessionPricePiasters != null) {
    return 'Calculated: ${egp(sessionPricePiasters)} × '
        '${_lecturesText(sessionCount)} = ${egp(totalPiasters)}';
  }
  final list = sessionPricePiasters == null
      ? null
      : sessionPricePiasters * sessionCount;
  final saving = list != null && list > totalPiasters
      ? ' (${egp(list - totalPiasters)} less than $sessionCount × ${egp(sessionPricePiasters!)})'
      : '';
  return 'Fixed price: ${egp(totalPiasters)} for ${_lecturesText(sessionCount)}'
      '$saving';
}

/// When a fixed package's total is not the class rate times its lectures.
String? rateDifferenceNotice({
  required PricingModel model,
  required int totalPiasters,
  required int? classRateTotalPiasters,
  required int sessionCount,
}) {
  if (model != PricingModel.fixed ||
      classRateTotalPiasters == null ||
      classRateTotalPiasters == totalPiasters) {
    return null;
  }
  return 'The class rate for ${_lecturesText(sessionCount)} is '
      '${egp(classRateTotalPiasters)}; this package is ${egp(totalPiasters)}. '
      'Check that this is what you meant.';
}

/// The English sentence for a refusal of the package functions.
String packageMessage(
  String reason, [
  Map<String, Object?> data = const {},
]) => switch (reason) {
  'invalid_kind' => 'Choose single session, monthly, full term or full year.',
  'invalid_dates' =>
    'Check the dates: the package must end on or after its first day, requests '
        'must open before it starts, and the closing date cannot be after the '
        'first lecture or before the opening date.',
  'month_too_long' => 'A monthly package covers one month at most (31 days).',
  'academic_year_required' => 'Choose the academic year of this package.',
  'academic_year_not_found' => 'That academic year does not exist.',
  'outside_academic_year' =>
    'The package must start and end inside the academic year you chose.',
  'invalid_pricing' => 'Choose calculated or fixed pricing.',
  'invalid_price' =>
    'Enter a price in EGP (and a session price for calculated '
        'pricing).',
  'times_missing' => 'Add the weekly lecture times of this class first.',
  'no_sessions' =>
    'No lecture of this class falls between those dates, so there is nothing '
        'to book.',
  'invalid_quota' => 'Seats per lecture must be between 1 and 1000.',
  'capacity_below_used' =>
    'Seats cannot be fewer than the most already taken at one lecture '
        '(${data['used'] ?? 'some'}).',
  'already_offered' =>
    'Those single sessions are already offered. Choose other dates.',
  'dates_committed' =>
    'Students hold seats or lectures have history, so the dates cannot change.',
  'price_committed' =>
    'A student holds a seat or has paid, so this package\'s price cannot '
        'change.',
  'last_lecture' =>
    'This is the only lecture of a package. Move it to another day instead.',
  'session_exists' => 'There is already a lecture at that date and time.',
  'terms_changed' => 'The package changed. Review it and try again.',
  _ => independenceMessage(reason),
};

// ---------------------------------------------------------------------------
// Calls

Future<PackageSetup> loadPackageSetup(
  ServerCall call,
  String offeringId,
) async => PackageSetup.fromJson(
  await serverAnswer(call, 'class_packages', {'p_offering_id': offeringId}),
);

Future<PackagePreview> previewPackage(
  ServerCall call,
  String offeringId,
  PackageDraft d,
) async => PackagePreview.fromJson(
  await serverAnswer(call, 'package_preview', {
    'p_offering_id': offeringId,
    'p_kind': d.kind.code,
    'p_starts_on': isoDate(d.startsOn),
    'p_ends_on': isoDate(d.endsOn),
    'p_opens_on': isoDate(d.opensOn),
    'p_closes_on': d.closesOn == null ? null : isoDate(d.closesOn!),
    'p_pricing_model': d.pricingModel.code,
    'p_session_price_piasters': d.sessionPricePiasters,
    'p_price_piasters': d.pricingModel == PricingModel.fixed
        ? d.pricePiasters
        : null,
    'p_academic_year_id': d.kind.needsAcademicYear ? d.academicYearId : null,
  }),
);

/// Saves a package of a center class (with the seats per lecture) or of a
/// teacher's own class. Returns the answer; throws [ServerRefusal].
Future<Map<String, Object?>> savePackage(
  ServerCall call, {
  required String offeringId,
  required bool independent,
  required PackageDraft draft,
  String? periodId,
}) => serverAnswer(
  call,
  independent ? 'teacher_save_package' : 'center_save_package',
  {
    'p_offering_id': offeringId,
    'p_period_id': periodId,
    'p_kind': draft.kind.code,
    'p_label': draft.label,
    'p_starts_on': isoDate(draft.startsOn),
    'p_ends_on': isoDate(draft.endsOn),
    'p_opens_on': isoDate(draft.opensOn),
    'p_closes_on': draft.closesOn == null ? null : isoDate(draft.closesOn!),
    'p_pricing_model': draft.pricingModel.code,
    'p_session_price_piasters': draft.sessionPricePiasters,
    'p_price_piasters': draft.pricingModel == PricingModel.fixed
        ? draft.pricePiasters
        : null,
    if (!independent) 'p_seat_capacity': draft.capacity,
    'p_bookings_open': draft.bookingsOpen,
    'p_academic_year_id': draft.kind.needsAcademicYear
        ? draft.academicYearId
        : null,
  },
);
