// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Thanawia';

  @override
  String get openSourceLicenses => 'Open-source licenses';

  @override
  String get navHome => 'Home';

  @override
  String get navExplore => 'Explore';

  @override
  String get navSaved => 'Saved';

  @override
  String get navProfile => 'Profile';

  @override
  String navTabA11y(String label, int position, int count) {
    return '$label, tab, $position of $count';
  }

  @override
  String get placeholderMessage =>
      'This screen will be built in the next phase.';

  @override
  String get pageNotFoundTitle => 'Page not found';

  @override
  String get pageNotFoundBody =>
      'This page doesn\'t exist or is no longer available.';

  @override
  String get goToHome => 'Go to Home';

  @override
  String get back => 'Back';

  @override
  String get teacherProfileTitle => 'Teacher profile';

  @override
  String get centerProfileTitle => 'Center profile';

  @override
  String get demoChip => 'Demo';

  @override
  String get demoListingA11y => 'Demo listing.';

  @override
  String get online => 'Online';

  @override
  String get onlineSubtitle => 'Classes held online';

  @override
  String get modeInPerson => 'In-person';

  @override
  String get modeOnline => 'Online';

  @override
  String get modeBoth => 'In-person & Online';

  @override
  String get modeBothA11y => 'In-person and Online';

  @override
  String priceAmount(String amount) {
    return 'EGP $amount';
  }

  @override
  String priceAmountFrom(String amount) {
    return 'From EGP $amount';
  }

  @override
  String get priceUnitSession => '/ session';

  @override
  String get priceUnitMonth => '/ month';

  @override
  String priceA11ySession(String amount) {
    return '$amount Egyptian pounds per session';
  }

  @override
  String priceA11yFromSession(String amount) {
    return 'from $amount Egyptian pounds per session';
  }

  @override
  String priceA11yMonth(String amount) {
    return '$amount Egyptian pounds per month';
  }

  @override
  String priceA11yFromMonth(String amount) {
    return 'from $amount Egyptian pounds per month';
  }

  @override
  String priceBannerA11ySession(String amount) {
    return 'Price: $amount Egyptian pounds per session';
  }

  @override
  String priceBannerA11yMonth(String amount) {
    return 'Price: $amount Egyptian pounds per month';
  }

  @override
  String areaLabel(String area, String governorate) {
    return '$area, $governorate';
  }

  @override
  String areaMore(String area, int count) {
    return '$area · +$count more';
  }

  @override
  String areaMoreA11y(String area, int count) {
    return '$area and $count more';
  }

  @override
  String branchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count branches',
      one: '1 branch',
    );
    return '$_temp0';
  }

  @override
  String centerBranchCount(String branch, int count) {
    return '$branch · $count branches';
  }

  @override
  String moreSubjects(String subjects, int count) {
    return '$subjects · +$count more';
  }

  @override
  String gradesOne(int level) {
    return 'Secondary $level';
  }

  @override
  String gradesTwo(int first, int second) {
    return 'Secondary $first & $second';
  }

  @override
  String gradesRange(int first, int last) {
    return 'Secondary $first–$last';
  }

  @override
  String gradesMany(String levels) {
    return 'Secondary $levels';
  }

  @override
  String get timeAm => 'AM';

  @override
  String get timePm => 'PM';

  @override
  String timeRangeSamePeriod(String start, String end, String period) {
    return '$start–$end $period';
  }

  @override
  String timeRangeDifferentPeriods(
    String start,
    String startPeriod,
    String end,
    String endPeriod,
  ) {
    return '$start $startPeriod–$end $endPeriod';
  }

  @override
  String slotLabel(String day, String time) {
    return '$day · $time';
  }

  @override
  String get weekdaySaturday => 'Saturday';

  @override
  String get weekdaySunday => 'Sunday';

  @override
  String get weekdayMonday => 'Monday';

  @override
  String get weekdayTuesday => 'Tuesday';

  @override
  String get weekdayWednesday => 'Wednesday';

  @override
  String get weekdayThursday => 'Thursday';

  @override
  String get weekdayFriday => 'Friday';

  @override
  String lastVerified(String date) {
    return 'Last verified $date';
  }

  @override
  String get locationLabel => 'Location';

  @override
  String locationA11y(String center, String branch) {
    return 'Location: $center, $branch. Double-tap to change.';
  }

  @override
  String get locationOnlineA11y => 'Location: Online. Double-tap to change.';

  @override
  String get chooseLocationTitle => 'Choose a location';

  @override
  String get closeLocationOptions => 'Close location options';

  @override
  String get branchLabel => 'Branch';

  @override
  String branchA11y(String branch) {
    return 'Branch: $branch. Double-tap to change.';
  }

  @override
  String get branchNoneSelectedA11y =>
      'Branch: none selected. Double-tap to choose a branch.';

  @override
  String get chooseBranchTitle => 'Choose a branch';

  @override
  String get chooseBranchPlaceholder => 'Choose a branch';

  @override
  String get closeBranchOptions => 'Close branch options';

  @override
  String get loadingTeachersA11y => 'Loading teachers';

  @override
  String get loadingCentersA11y => 'Loading centers';

  @override
  String dateShort(int day, String month, int year) {
    return '$day $month $year';
  }

  @override
  String get monthJan => 'Jan';

  @override
  String get monthFeb => 'Feb';

  @override
  String get monthMar => 'Mar';

  @override
  String get monthApr => 'Apr';

  @override
  String get monthMay => 'May';

  @override
  String get monthJun => 'Jun';

  @override
  String get monthJul => 'Jul';

  @override
  String get monthAug => 'Aug';

  @override
  String get monthSep => 'Sep';

  @override
  String get monthOct => 'Oct';

  @override
  String get monthNov => 'Nov';

  @override
  String get monthDec => 'Dec';

  @override
  String get demoContentCaption => 'Demo content';

  @override
  String get homeAreaChoose => 'Choose area';

  @override
  String homeAreaA11y(String area) {
    return 'Area: $area. Change area';
  }

  @override
  String homeAreaChanged(String area) {
    return 'Showing results for $area';
  }

  @override
  String get chooseAreaTitle => 'Choose area';

  @override
  String get closeAreaOptions => 'Close area options';

  @override
  String get searchPlaceholder => 'Teacher, subject, or center';

  @override
  String get searchPlaceholderShort => 'Search';

  @override
  String get searchA11y => 'Search teachers, subjects, or centers';

  @override
  String get homeTeachersTitle => 'Explore teachers';

  @override
  String get homeCentersTitle => 'Explore centers';

  @override
  String get seeAll => 'See all';

  @override
  String get seeAllTeachersA11y => 'See all teachers';

  @override
  String get seeAllCentersA11y => 'See all centers';

  @override
  String homeEmptyTeachersTitle(String area) {
    return 'No teachers listed in $area yet';
  }

  @override
  String get homeEmptyTeachersBody =>
      'We\'re adding verified teachers. Try another area or explore all teachers.';

  @override
  String get homeEmptyTeachersAction => 'Explore all teachers';

  @override
  String homeEmptyCentersTitle(String area) {
    return 'No centers listed in $area yet';
  }

  @override
  String get homeEmptyCentersBody => 'Try another area or explore all centers.';

  @override
  String get homeEmptyCentersAction => 'Explore all centers';

  @override
  String get homeChangeArea => 'Change area';

  @override
  String get homeNoAreaTitle => 'Choose your area';

  @override
  String get homeNoAreaBody =>
      'Pick your area to see teachers and centers near you.';

  @override
  String get homeErrorTeachers => 'Couldn\'t load teachers';

  @override
  String get homeErrorCenters => 'Couldn\'t load centers';

  @override
  String get tryAgain => 'Try again';

  @override
  String get errorTitle => 'Something went wrong';

  @override
  String get homeErrorBody =>
      'We couldn\'t load your home page. Please try again.';

  @override
  String get offlineTitle => 'You\'re offline';

  @override
  String get offlineBody => 'Check your connection and try again.';

  @override
  String get refreshFailed => 'Couldn\'t refresh. Showing earlier results.';
}
