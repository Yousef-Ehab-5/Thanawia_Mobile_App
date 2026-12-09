import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/display/proto_format.dart';

// How a booking package is named and priced on screen (migration 55). The wording
// never implies a standard number of lectures: a package is "EGP 450 for 3
// sessions", and the page says how that total was set.

/// "Single session", "Monthly package", "Full term", "Full year".
String packageTypeName(PeriodKind kind) => switch (kind) {
  PeriodKind.lecture => 'Single session',
  PeriodKind.month => 'Monthly package',
  PeriodKind.term => 'Full term',
  PeriodKind.year => 'Full year',
  PeriodKind.course => 'Full course',
};

/// The heading above the packages of one type.
String packageTypeHeading(PeriodKind kind) => switch (kind) {
  PeriodKind.lecture => 'Single sessions',
  PeriodKind.month => 'Monthly packages',
  PeriodKind.term => 'Full term',
  PeriodKind.year => 'Full year',
  PeriodKind.course => 'Full course',
};

/// The order the types are offered in.
int packageTypeOrder(PeriodKind kind) => switch (kind) {
  PeriodKind.lecture => 0,
  PeriodKind.month => 1,
  PeriodKind.term => 2,
  PeriodKind.course => 3,
  PeriodKind.year => 4,
};

/// "Monthly package: December 2026" / "Single session: Mon 14 Dec".
String packageTitle(BookingPeriod p) => p.kind == PeriodKind.lecture
    ? 'Single session: ${fmtDate(p.firstSession.date)}'
    : '${packageTypeName(p.kind)}: ${p.label}';

/// "EGP 450 for 3 sessions" (never "per month": the lectures decide the total).
String packagePriceLabel(BookingPeriod p) => p.kind == PeriodKind.lecture
    ? '${p.price}'
    : '${p.price} for ${fmtSessions(p.sessionCount)}';

/// One line of a price breakdown.
final class PriceLine {
  const PriceLine(this.label, this.value, {this.emphasis = false});

  final String label;
  final String value;
  final bool emphasis;

  @override
  bool operator ==(Object other) =>
      other is PriceLine &&
      other.label == label &&
      other.value == value &&
      other.emphasis == emphasis;

  @override
  int get hashCode => Object.hash(label, value, emphasis);

  @override
  String toString() => '$label: $value';
}

/// The complete price breakdown of a package, as the student reviews it.
///
/// * Calculated: "Session price EGP 150", "Included sessions 3", "Total EGP 450".
/// * Fixed with a known session price: the package price, the lectures one by
///   one and what is saved (only when it is a saving).
/// * Fixed without one: the package price and the lectures it includes.
List<PriceLine> priceBreakdown(BookingPeriod p) {
  final count = fmtSessions(p.sessionCount);
  if (p.kind == PeriodKind.lecture) {
    return [PriceLine('Price', '${p.price}', emphasis: true)];
  }
  if (p.pricingModel == PricingModel.calculated && p.sessionPrice != null) {
    return [
      PriceLine('Session price', '${p.sessionPrice}'),
      PriceLine('Included sessions', '${p.sessionCount}'),
      PriceLine(
        'Total',
        '${p.sessionPrice} × ${p.sessionCount} = ${p.price}',
        emphasis: true,
      ),
    ];
  }
  final list = p.listPrice;
  return [
    PriceLine('Package price', '${p.price} (set by the organizer)'),
    PriceLine('Included sessions', count),
    if (list != null && p.sessionPrice != null)
      PriceLine(
        'Sessions one by one',
        '${p.sessionPrice} × ${p.sessionCount} = $list',
      ),
    if (p.discount.piasters > 0) PriceLine('You save', '${p.discount}'),
    PriceLine('Total', '${p.price}', emphasis: true),
  ];
}
