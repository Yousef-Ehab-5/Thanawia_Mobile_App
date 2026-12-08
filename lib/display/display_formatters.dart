import 'package:thanawia/core/grade_span.dart';
import 'package:thanawia/core/names.dart';
import 'package:thanawia/core/number_format.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/price.dart';
import 'package:thanawia/data/models/schedule_slot.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// A price ready to show (design system §7.12): the amount and unit are
/// separate so a line can break only between them.
final class PriceDisplay {
  const PriceDisplay({
    required this.amount,
    required this.unit,
    required this.semanticLabel,
    required this.bannerSemanticLabel,
  });

  /// "EGP 200" or "From EGP 200".
  final String amount;

  /// "/ session" or "/ month".
  final String unit;

  /// Spoken: "200 Egyptian pounds per session" / "from 200 …".
  final String semanticLabel;

  /// Spoken on the profile's price banner: "Price: 200 Egyptian pounds …".
  final String bannerSemanticLabel;

  @override
  bool operator ==(Object other) =>
      other is PriceDisplay &&
      other.amount == amount &&
      other.unit == unit &&
      other.semanticLabel == semanticLabel &&
      other.bannerSemanticLabel == bannerSemanticLabel;

  @override
  int get hashCode =>
      Object.hash(amount, unit, semanticLabel, bannerSemanticLabel);

  @override
  String toString() => 'PriceDisplay($amount $unit)';
}

/// Turns models into the text students read, using the English strings in
/// `lib/l10n/app_en.arb`. ViewModels call it, so Views never format anything
/// (ADR-001). Formatting rules come from the approved specs (S04–S08) and
/// design system §10.
final class DisplayFormatters {
  const DisplayFormatters(this._l10n);

  final AppLocalizations _l10n;

  /// The price for a card or row, from several offerings: "From EGP 200 /
  /// session" when they differ (FR-2). Prices without a verified amount never
  /// reach here (see `PriceSummary`).
  PriceDisplay price(PriceSummary summary) => _price(
    summary.unit,
    formatPoundsAmount(summary.lowest),
    from: summary.varies,
  );

  /// The exact price of one offering: never "From" (S07 §4.7).
  PriceDisplay offeringPrice(Price price) =>
      _price(price.unit, formatPoundsAmount(price.amount), from: false);

  PriceDisplay _price(PriceUnit unit, String amount, {required bool from}) {
    return PriceDisplay(
      amount: from ? _l10n.priceAmountFrom(amount) : _l10n.priceAmount(amount),
      unit: switch (unit) {
        PriceUnit.perSession => _l10n.priceUnitSession,
        PriceUnit.perMonth => _l10n.priceUnitMonth,
        PriceUnit.perCourse => _l10n.priceUnitCourse,
      },
      semanticLabel: switch ((unit, from)) {
        (PriceUnit.perSession, false) => _l10n.priceA11ySession(amount),
        (PriceUnit.perSession, true) => _l10n.priceA11yFromSession(amount),
        (PriceUnit.perMonth, false) => _l10n.priceA11yMonth(amount),
        (PriceUnit.perMonth, true) => _l10n.priceA11yFromMonth(amount),
        (PriceUnit.perCourse, false) => _l10n.priceA11yCourse(amount),
        (PriceUnit.perCourse, true) => _l10n.priceA11yFromCourse(amount),
      },
      bannerSemanticLabel: switch (unit) {
        PriceUnit.perSession => _l10n.priceBannerA11ySession(amount),
        PriceUnit.perMonth => _l10n.priceBannerA11yMonth(amount),
        PriceUnit.perCourse => _l10n.priceBannerA11yCourse(amount),
      },
    );
  }

  /// "Online".
  String get onlineLabel => _l10n.online;

  /// "Private group".
  String get privateGroupLabel => _l10n.privateGroup;

  /// "Classes held online": subtitle of the Online location option.
  String get onlineSubtitle => _l10n.onlineSubtitle;

  /// "Demo listing." for the end of a screen-reader label.
  String get demoListingSpoken => _l10n.demoListingA11y;

  /// "Shoubra, Cairo".
  String areaLabel(Area area) => _l10n.areaLabel(area.name, area.governorate);

  /// The label of an area in a picker: "Shoubra, Cairo", with "No longer
  /// offered" added for the student's own area after an administrator switched
  /// it off (it still applies to them, but cannot be newly chosen).
  String areaPickerLabel(Area area) => area.active
      ? areaLabel(area)
      : '${areaLabel(area)} · ${_l10n.areaNoLongerOffered}';

  /// The words a picker's search also matches: the Arabic names.
  String? areaSearchText(Area area) {
    final words = [?area.nameAr, ?area.governorateAr];
    return words.isEmpty ? null : words.join(' ');
  }

  /// "Shoubra, Cairo · +1 more".
  String areaWithMore(Area area, int more) =>
      _l10n.areaMore(areaLabel(area), more);

  /// "Shoubra, Cairo and 1 more", for screen readers.
  String areaWithMoreSpoken(Area area, int more) =>
      _l10n.areaMoreA11y(areaLabel(area), more);

  /// "In-person", "Online" or "In-person & Online".
  String modeLabel(Set<TeachingMode> modes) {
    if (modes.length > 1) return _l10n.modeBoth;
    return modes.contains(TeachingMode.online)
        ? _l10n.modeOnline
        : _l10n.modeInPerson;
  }

  /// The spoken form of [modeLabel].
  String modeSpoken(Set<TeachingMode> modes) =>
      modes.length > 1 ? _l10n.modeBothA11y : modeLabel(modes);

  /// The branch's name as shown beside its center. A branch entered with the
  /// center's own name is called by its area ("Shoubra branch"), so a screen
  /// does not print one name twice and two branches can be told apart.
  String branchLabel(BranchInfo info) =>
      sameName(info.branch.name, info.center.name)
      ? _l10n.branchInArea(info.area.name)
      : info.branch.name;

  /// "1 branch" / "2 branches".
  String branchCount(int count) => _l10n.branchCount(count);

  /// "Shoubra branch · 2 branches", or just the branch name when the center
  /// has a single branch.
  String branchWithCount(String branchName, int count) =>
      count > 1 ? _l10n.centerBranchCount(branchName, count) : branchName;

  /// Up to three subject names joined with " · ", then "· +n more" (S05
  /// §4.6). `null` when there are none.
  String? subjectsLine(List<String> names) {
    if (names.isEmpty) return null;
    const shown = 3;
    final joined = names.take(shown).join(' · ');
    final more = names.length - shown;
    return more > 0 ? _l10n.moreSubjects(joined, more) : joined;
  }

  /// "Secondary 3", "Secondary 2 & 3", "Secondary 1–3"; `null` when the grades
  /// are unknown (S07 §4.3).
  String? gradesLabel(Iterable<Grade> grades) {
    return switch (GradeSpan.of(grades.map((g) => g.level))) {
      NoGrades() => null,
      OneGrade(:final level) => _l10n.gradesOne(level),
      TwoGrades(:final first, :final second) => _l10n.gradesTwo(first, second),
      GradeRange(:final first, :final last) => _l10n.gradesRange(first, last),
      ManyGrades(:final levels) => _l10n.gradesMany(levels.join(', ')),
    };
  }

  /// "Sunday".
  String weekday(Weekday day) => switch (day) {
    Weekday.saturday => _l10n.weekdaySaturday,
    Weekday.sunday => _l10n.weekdaySunday,
    Weekday.monday => _l10n.weekdayMonday,
    Weekday.tuesday => _l10n.weekdayTuesday,
    Weekday.wednesday => _l10n.weekdayWednesday,
    Weekday.thursday => _l10n.weekdayThursday,
    Weekday.friday => _l10n.weekdayFriday,
  };

  /// "6:00–8:00 PM", or "11:00 AM–1:00 PM" across noon (12-hour clock, en
  /// dash).
  String timeRange(ClockTime start, ClockTime end) {
    String clock(ClockTime t) =>
        '${t.hour12}:${t.minute.toString().padLeft(2, '0')}';
    String period(ClockTime t) => t.isPm ? _l10n.timePm : _l10n.timeAm;
    if (start.isPm == end.isPm) {
      return _l10n.timeRangeSamePeriod(clock(start), clock(end), period(end));
    }
    return _l10n.timeRangeDifferentPeriods(
      clock(start),
      period(start),
      clock(end),
      period(end),
    );
  }

  /// "Sunday · 6:00–8:00 PM".
  String slotLabel(ScheduleSlot slot) =>
      _l10n.slotLabel(weekday(slot.day), timeRange(slot.start, slot.end));

  /// The spoken form of a slot: "Wednesday 6:00 to 8:00 PM".
  String slotSpoken(ScheduleSlot slot) =>
      '${weekday(slot.day)} '
      '${timeRange(slot.start, slot.end).replaceAll('–', ' to ')}';

  /// "9 Nov 2026".
  String date(CalendarDate date) =>
      _l10n.dateShort(date.day, _month(date.month), date.year);

  String _month(int month) => switch (month) {
    1 => _l10n.monthJan,
    2 => _l10n.monthFeb,
    3 => _l10n.monthMar,
    4 => _l10n.monthApr,
    5 => _l10n.monthMay,
    6 => _l10n.monthJun,
    7 => _l10n.monthJul,
    8 => _l10n.monthAug,
    9 => _l10n.monthSep,
    10 => _l10n.monthOct,
    11 => _l10n.monthNov,
    _ => _l10n.monthDec,
  };

  /// "Last verified 9 Nov 2026".
  String lastVerified(CalendarDate date) => _l10n.lastVerified(this.date(date));
}
