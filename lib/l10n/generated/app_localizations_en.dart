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
  String get navSchedule => 'Schedule';

  @override
  String get scheduleTitle => 'Schedule';

  @override
  String get scheduleDemoBanner =>
      'Demo build. No booking, reminder or notification is active, and nothing is sent.';

  @override
  String get scheduleEmptyTitle => 'Nothing scheduled yet';

  @override
  String get scheduleEmptyBody =>
      'Booking a place in a class isn\'t available in the app yet. Classes you book will appear here once it is.';

  @override
  String get scheduleLoadingA11y => 'Loading your schedule';

  @override
  String get scheduleExploreAction => 'Explore teachers';

  @override
  String get scheduleErrorTitle => 'We couldn\'t load your schedule.';

  @override
  String scheduleSummaryUpcoming(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count upcoming sessions',
      one: '1 upcoming session',
    );
    return '$_temp0';
  }

  @override
  String scheduleSummaryAwaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count requests awaiting a center\'s decision',
      one: '1 request awaiting a center\'s decision',
    );
    return '$_temp0';
  }

  @override
  String scheduleSummaryPast(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count past or canceled items',
      one: '1 past or canceled item',
    );
    return '$_temp0';
  }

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
  String branchInArea(String area) {
    return '$area branch';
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
  String get locationGovernorates => 'Governorates';

  @override
  String get locationAreas => 'Areas';

  @override
  String get locationAllGovernorates => 'All governorates';

  @override
  String locationSelected(String place) {
    return 'Selected: $place';
  }

  @override
  String locationAreaCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count areas',
      one: '1 area',
    );
    return '$_temp0';
  }

  @override
  String get locationLoading => 'Loading places';

  @override
  String get locationEmptyTitle => 'No areas yet';

  @override
  String get locationEmptyBody => 'Areas appear here once they are added.';

  @override
  String get locationSavedCopy =>
      'Not connected. Showing the places saved on this device.';

  @override
  String locationSavedArea(String place) {
    return 'Back to your saved area: $place';
  }

  @override
  String get subjectsHeading => 'Subjects';

  @override
  String get viewAll => 'View all';

  @override
  String get viewAllSubjectsA11y => 'View all subjects';

  @override
  String get allSubjectsTitle => 'All subjects';

  @override
  String get closeSubjects => 'Close subjects';

  @override
  String get searchSubjectsHint => 'Search subjects';

  @override
  String get noSubjectMatches => 'No subject matches your search.';

  @override
  String get yourSubjects => 'Your subjects';

  @override
  String get otherSubjects => 'Other subjects';

  @override
  String get noSubjectsYet => 'No subjects yet';

  @override
  String get showAllSubjects => 'Show all subjects';

  @override
  String get showMySubjects => 'Show my subjects only';

  @override
  String noSubjectTeachersTitle(String subject) {
    return 'No $subject teachers yet';
  }

  @override
  String noSubjectCentersTitle(String subject) {
    return 'No centers teach $subject yet';
  }

  @override
  String get noSubjectBody => 'They appear here once classes are published.';

  @override
  String noSubjectInAreaTeachersTitle(String subject, String area) {
    return 'No $subject teachers in $area';
  }

  @override
  String noSubjectInAreaCentersTitle(String subject, String area) {
    return 'No centers teach $subject in $area';
  }

  @override
  String get noSubjectInAreaBody => 'There are some in other areas.';

  @override
  String get closeAreaOptions => 'Close area options';

  @override
  String get searchAreasHint => 'Search area or governorate';

  @override
  String get noAreaMatches => 'No area matches your search.';

  @override
  String get areasUnavailable =>
      'The list of areas could not be loaded. Check your connection and try again.';

  @override
  String get areaNoLongerOffered => 'No longer offered';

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

  @override
  String get exploreTitle => 'Explore';

  @override
  String get tabTeachers => 'Teachers';

  @override
  String get tabCenters => 'Centers';

  @override
  String get searchPlaceholderCenters => 'Center, area, or subject';

  @override
  String get searchA11yCenters => 'Search centers, areas, or subjects';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get filter => 'Filter';

  @override
  String filterCount(int count) {
    return 'Filter · $count';
  }

  @override
  String filterCountA11y(int count) {
    return 'Filter, $count active';
  }

  @override
  String sortLabel(String option) {
    return 'Sort: $option';
  }

  @override
  String sortA11y(String option) {
    return 'Sort: $option. Change sort order';
  }

  @override
  String removeFilterA11y(String label) {
    return 'Remove filter: $label';
  }

  @override
  String get reset => 'Reset';

  @override
  String resultsTeachers(int count, String area, String grade) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count teachers',
      one: '1 teacher',
    );
    return '$_temp0 in $area · $grade';
  }

  @override
  String resultsCenters(int count, String area, String grade) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count centers',
      one: '1 center',
    );
    return '$_temp0 in $area · $grade';
  }

  @override
  String resultsMatching(String results, String query) {
    return '$results matching “$query”';
  }

  @override
  String get allAreas => 'All areas';

  @override
  String get allAreasLower => 'all areas';

  @override
  String get allGrades => 'All grades';

  @override
  String get allGradesLower => 'all grades';

  @override
  String maxPriceChip(String amount) {
    return 'Up to EGP $amount';
  }

  @override
  String get filtersTitle => 'Filters';

  @override
  String get closeFilters => 'Close filters';

  @override
  String get filterGroupSubject => 'Subject';

  @override
  String get filterGroupGrade => 'Grade';

  @override
  String get filterGroupArea => 'Area';

  @override
  String get filterGroupMode => 'Teaching mode';

  @override
  String get filterGroupMaxPrice => 'Max price per session';

  @override
  String get filterGroupDay => 'Day';

  @override
  String get priceAny => 'Any';

  @override
  String get maxPriceNote =>
      'Applies to per-session prices. Classes priced per month are hidden while a max price is set.';

  @override
  String showResultsTeachers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count teachers',
      one: '1 teacher',
    );
    return 'Show $_temp0';
  }

  @override
  String showResultsCenters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count centers',
      one: '1 center',
    );
    return 'Show $_temp0';
  }

  @override
  String get noMatchingTeachers => 'No matching teachers';

  @override
  String get noMatchingCenters => 'No matching centers';

  @override
  String get countingResults => 'Counting…';

  @override
  String get sortTitle => 'Sort by';

  @override
  String get closeSort => 'Close sort options';

  @override
  String get sortRelevant => 'Most relevant';

  @override
  String get sortPriceAsc => 'Price: low to high';

  @override
  String get sortPriceDesc => 'Price: high to low';

  @override
  String get sortVerified => 'Recently verified';

  @override
  String get sortName => 'Name (A–Z)';

  @override
  String get loadingMoreA11y => 'Loading more results';

  @override
  String noResultsSearchTitle(String query) {
    return 'No results for “$query”';
  }

  @override
  String get noResultsSearchBody =>
      'Check the spelling or try a different subject.';

  @override
  String get noResultsFiltersTitleTeachers => 'No teachers match your filters';

  @override
  String get noResultsFiltersTitleCenters => 'No centers match your filters';

  @override
  String get noResultsFiltersBody => 'Try removing a filter.';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String emptyAreaTitleTeachers(String area) {
    return 'No teachers listed in $area yet';
  }

  @override
  String emptyAreaTitleCenters(String area) {
    return 'No centers listed in $area yet';
  }

  @override
  String get emptyAreaBody =>
      'We\'re adding verified listings. Try another area.';

  @override
  String get showAllAreas => 'Show all areas';

  @override
  String get errorLoadTeachers => 'Couldn\'t load teachers';

  @override
  String get errorLoadCenters => 'Couldn\'t load centers';

  @override
  String get errorBodyGeneric => 'Something went wrong. Please try again.';

  @override
  String get loadMoreError => 'Couldn\'t load more results.';

  @override
  String get showResultsUnknown => 'Show results';

  @override
  String teacherPhotoA11y(String name) {
    return 'Photo of $name';
  }

  @override
  String get aboutTitle => 'About';

  @override
  String get locationsTitle => 'Teaching locations';

  @override
  String locationsTitleCount(int count) {
    return 'Teaching locations ($count)';
  }

  @override
  String get inPersonClasses => 'In-person classes';

  @override
  String get onlineClasses => 'Online classes';

  @override
  String openCenterA11y(String center, String branch) {
    return 'Open $center, $branch';
  }

  @override
  String locationChangedA11y(String location) {
    return 'Showing schedule and price for $location';
  }

  @override
  String offeringHeading(String group, String grades) {
    return '$group · $grades';
  }

  @override
  String get noScheduleTitle => 'Schedule not available';

  @override
  String get noScheduleBody =>
      'The schedule for this location hasn\'t been confirmed yet.';

  @override
  String get priceUnavailable => 'Price not available';

  @override
  String scheduleAndPriceVerified(String date) {
    return 'Schedule and price last verified $date';
  }

  @override
  String get contactTeacher => 'Contact teacher';

  @override
  String get contactCenter => 'Contact center';

  @override
  String get directions => 'Directions';

  @override
  String centerHandlesInquiries(String center) {
    return 'Inquiries for this location are handled by $center. You won\'t be contacting the teacher directly.';
  }

  @override
  String get contactUnavailable =>
      'Contact details for this teacher aren\'t available yet.';

  @override
  String get demoNoteContactDirections =>
      'Demo listing: contact and directions are disabled.';

  @override
  String get demoNoteContact => 'Demo listing: contact is disabled.';

  @override
  String get contactDisabledA11y =>
      'Contact teacher, dimmed. Demo listing: contact is disabled.';

  @override
  String get directionsDisabledA11y =>
      'Directions, dimmed. Demo listing: directions are disabled.';

  @override
  String get loadingProfileA11y => 'Loading teacher profile';

  @override
  String get profileErrorBody =>
      'We couldn\'t load this profile. Please try again.';

  @override
  String get teacherNotListedTitle => 'This teacher is no longer listed';

  @override
  String get teacherNotListedBody =>
      'The listing may have been removed or is being updated.';

  @override
  String get backToExplore => 'Back to Explore';

  @override
  String get locationUnavailableNotice =>
      'This location is no longer available. Please choose another location.';

  @override
  String get locationNoneSelectedA11y =>
      'Location: none selected. Double-tap to choose a location.';

  @override
  String centerPhotoA11y(String center) {
    return 'Photo of $center';
  }

  @override
  String branchChangedA11y(String branch) {
    return 'Showing classes, teachers and schedule for $branch';
  }

  @override
  String get teachersAtBranchTitle => 'Teachers at this branch';

  @override
  String seeAllCount(int count) {
    return 'See all ($count)';
  }

  @override
  String seeAllTeachersAtBranchA11y(int count) {
    return 'See all $count teachers at this branch';
  }

  @override
  String get showFewer => 'Show fewer';

  @override
  String get showFewerTeachersA11y => 'Show fewer teachers';

  @override
  String get noTeachersAtBranchTitle => 'No teachers listed at this branch yet';

  @override
  String get noTeachersAtBranchBody =>
      'We\'re adding verified teachers for this branch.';

  @override
  String get weeklyScheduleTitle => 'Weekly schedule';

  @override
  String slotDetail(String subject, String teacher) {
    return '$subject · $teacher';
  }

  @override
  String slotDetailGroup(String subject, String teacher, String group) {
    return '$subject · $teacher · $group';
  }

  @override
  String get branchScheduleUnavailableTitle => 'Schedule not available';

  @override
  String get branchScheduleUnavailableBody =>
      'The schedule for this branch hasn\'t been confirmed yet.';

  @override
  String branchLastVerified(String date) {
    return 'Branch information last verified $date';
  }

  @override
  String get branchContactUnavailable =>
      'Contact details for this branch aren\'t available yet.';

  @override
  String contactCenterDisabledA11y(String branch) {
    return 'Contact center, $branch, dimmed. Demo listing: contact is disabled.';
  }

  @override
  String branchDirectionsDisabledA11y(String branch) {
    return 'Directions to $branch, dimmed. Demo listing: directions are disabled.';
  }

  @override
  String get branchUnavailableNotice =>
      'This branch is no longer available. Please choose another branch.';

  @override
  String get loadingCenterA11y => 'Loading center profile';

  @override
  String get centerErrorBody =>
      'We couldn\'t load this center. Please try again.';

  @override
  String get centerNotListedTitle => 'This center is no longer listed';

  @override
  String get centerNotListedBody =>
      'The listing may have been removed or is being updated.';

  @override
  String contactSheetTitle(String name) {
    return 'Contact $name';
  }

  @override
  String contactCenterSheetTitle(String center) {
    return 'Contact $center';
  }

  @override
  String contactBranchSheetTitle(String center, String branch) {
    return 'Contact $center · $branch';
  }

  @override
  String get contactCall => 'Call';

  @override
  String get contactWhatsApp => 'WhatsApp';

  @override
  String contactNumberSpoken(String digits) {
    return 'plus $digits';
  }

  @override
  String contactOptionA11y(String action, String number) {
    return '$action, $number';
  }

  @override
  String get closeContactOptions => 'Close contact options';

  @override
  String couldntOpenApp(String app) {
    return 'Couldn\'t open $app. Try another option.';
  }

  @override
  String get appNamePhone => 'phone';

  @override
  String get appNameWhatsApp => 'WhatsApp';

  @override
  String get appNameMaps => 'maps';

  @override
  String get onboardingTitle => 'Welcome to Thanawia';

  @override
  String get onboardingIntro =>
      'Tell us about your studies. Your grade and area choose the teachers and centers you see first.';

  @override
  String get studyPreferencesTitle => 'Study preferences';

  @override
  String get gradeHeading => 'Grade';

  @override
  String get systemHeading => 'Education system';

  @override
  String get trackHeading => 'Academic track';

  @override
  String get areaHeading => 'Area';

  @override
  String get systemNotDecidedYet => 'Not decided yet';

  @override
  String get systemChangeLaterCaption =>
      'You can change this later in Study preferences.';

  @override
  String noTrackForGrade(String grade) {
    return '$grade has no track to choose.';
  }

  @override
  String get trackOptionsChangedHint =>
      'Your track options changed. Choose your academic track.';

  @override
  String get trackOptionsChangedAnnouncement =>
      'Track options changed. Choose your academic track.';

  @override
  String get systemClearedHint =>
      '“Not decided yet” is only for Secondary 1. Choose your education system.';

  @override
  String systemClearedAnnouncement(String grade) {
    return '$grade selected. “Not decided yet” is only for Secondary 1. Choose your education system.';
  }

  @override
  String gradeSelectedAnnouncement(String grade) {
    return '$grade selected.';
  }

  @override
  String get privacyInAccount =>
      'Your choices are saved with your account. No location permission is needed.';

  @override
  String get privacyOnDevice =>
      'Your choices stay on this device. No location permission is needed.';

  @override
  String get continueAction => 'Continue';

  @override
  String get saveChangesAction => 'Save changes';

  @override
  String get errorChooseGrade => 'Choose your grade.';

  @override
  String get errorChooseSystem => 'Choose your education system.';

  @override
  String get errorChooseTrack => 'Choose your academic track.';

  @override
  String get errorChooseArea => 'Choose your area.';

  @override
  String get savedDetailsInvalidBanner =>
      'Some of your saved details are no longer available. Please check them.';

  @override
  String get savedDetailsUnreadableBanner =>
      'We couldn\'t read your saved details. Please choose them again.';

  @override
  String get studyPreferencesUpdated => 'Study preferences updated';

  @override
  String get studyPreferencesSaveFailed =>
      'We couldn\'t save your choices. Try again.';

  @override
  String get profileRowUndecided => 'Education system not decided';

  @override
  String get loadingStudyA11y => 'Loading your study details';

  @override
  String get studyAreaA11yChoose => 'Area: Choose area. Double-tap to choose.';

  @override
  String studyAreaA11yChange(String area) {
    return 'Area: $area. Double-tap to change.';
  }

  @override
  String get availableClassesTitle => 'Available classes';

  @override
  String seeAllClassesA11y(int count) {
    return 'See all $count classes at this branch';
  }

  @override
  String get showFewerClassesA11y => 'Show fewer classes';

  @override
  String get noClassesAtBranchTitle => 'No classes listed at this branch yet';

  @override
  String get noClassesAtBranchBody =>
      'We\'re adding verified classes for this branch.';

  @override
  String openingInformationA11y(String text) {
    return 'Opening information: $text';
  }

  @override
  String get filterGroupStudies => 'Your studies';

  @override
  String get studiesOnlyChip => 'Classes for my studies';

  @override
  String get studiesOnlyNote =>
      'Hides classes for another system, grade or track. Classes not classified yet stay.';

  @override
  String get classForLabel => 'For';

  @override
  String get classNotClassified => 'Not classified yet';

  @override
  String get classAllTracks => 'All tracks';

  @override
  String get classFitsStudies => 'Matches your studies';

  @override
  String get classOtherStudies => 'For another system, grade or track';

  @override
  String get priceUnitCourse => '/ course';

  @override
  String priceA11yCourse(String amount) {
    return '$amount Egyptian pounds per course';
  }

  @override
  String priceA11yFromCourse(String amount) {
    return 'from $amount Egyptian pounds per course';
  }

  @override
  String priceBannerA11yCourse(String amount) {
    return 'Price: $amount Egyptian pounds per course';
  }

  @override
  String get privateGroup => 'Private group';

  @override
  String get privateGroupAddressNote =>
      'The address is shared after your booking is confirmed';

  @override
  String get hybridClasses => 'In person and online';

  @override
  String get deliveryInPerson => 'In person';

  @override
  String get deliveryOnline => 'Online';

  @override
  String get deliveryHybrid => 'Hybrid';

  @override
  String onlinePlatformLine(String platform) {
    return 'Held on $platform';
  }

  @override
  String get teacherVerified => 'Verified';

  @override
  String get teacherExperienceTitle => 'Experience';

  @override
  String get teacherQualificationsTitle => 'Qualifications';

  @override
  String get teacherSubjectsTitle => 'Subjects';

  @override
  String get teacherOwnWords =>
      'Provided by the teacher. Thanawia has not checked it.';

  @override
  String get officialLinksTitle => 'Official links';

  @override
  String get learningPlatformTitle => 'Online learning platform';

  @override
  String get learningPlatformBody =>
      'This is the teacher\'s own platform, outside Thanawia. Thanawia never asks for your password for it.';

  @override
  String get visitLearningPlatform => 'Visit learning platform';

  @override
  String externalLinkA11y(String name, String host) {
    return '$name, opens $host outside Thanawia';
  }

  @override
  String get couldntOpenLink => 'Couldn\'t open the link.';

  @override
  String get linkWebsite => 'Website';

  @override
  String get linkFacebook => 'Facebook';

  @override
  String get linkInstagram => 'Instagram';

  @override
  String get linkYouTube => 'YouTube';

  @override
  String get linkTikTok => 'TikTok';

  @override
  String get linkWhatsApp => 'Professional WhatsApp';

  @override
  String get linkOther => 'Link';

  @override
  String get linkLms => 'Learning platform';

  @override
  String get classesTitle => 'Classes';

  @override
  String get classTabAll => 'All classes';

  @override
  String get classTabCenters => 'Educational centers';

  @override
  String get classTabPrivate => 'Private groups';

  @override
  String get classTabOnline => 'Online';
}
