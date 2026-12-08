import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// App name shown by the operating system and in the app.
  ///
  /// In en, this message translates to:
  /// **'Thanawia'**
  String get appTitle;

  /// Link that opens the list of open-source licenses (fonts and packages). Later shown in Profile > About.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get openSourceLicenses;

  /// Bottom navigation tab label: Home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// Bottom navigation tab label: Explore (search teachers and centers).
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get navExplore;

  /// Bottom navigation tab label: Schedule (the student's classes and booking requests; it replaced Saved).
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get navSchedule;

  /// Heading of the Schedule tab and of the weekly schedule on the teacher profile (one key, two uses).
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get scheduleTitle;

  /// Banner on the Schedule tab in demo builds, so the interim screen never implies live bookings or reminders.
  ///
  /// In en, this message translates to:
  /// **'Demo build. No booking, reminder or notification is active, and nothing is sent.'**
  String get scheduleDemoBanner;

  /// Title of the Schedule tab while the student has no classes or requests.
  ///
  /// In en, this message translates to:
  /// **'Nothing scheduled yet'**
  String get scheduleEmptyTitle;

  /// Explanation on the Schedule tab's interim empty state. It must not promise a date or imply that booking or reminders work today.
  ///
  /// In en, this message translates to:
  /// **'Booking a place in a class isn\'t available in the app yet. Classes you book will appear here once it is.'**
  String get scheduleEmptyBody;

  /// Screen-reader announcement while the Schedule tab loads.
  ///
  /// In en, this message translates to:
  /// **'Loading your schedule'**
  String get scheduleLoadingA11y;

  /// Button on the Schedule empty state that opens Explore.
  ///
  /// In en, this message translates to:
  /// **'Explore teachers'**
  String get scheduleExploreAction;

  /// Title when the Schedule could not be loaded.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load your schedule.'**
  String get scheduleErrorTitle;

  /// Interim Schedule summary: confirmed sessions that have not happened yet.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 upcoming session} other{{count} upcoming sessions}}'**
  String scheduleSummaryUpcoming(int count);

  /// Interim Schedule summary: bookings and registrations waiting for a center.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 request awaiting a center\'s decision} other{{count} requests awaiting a center\'s decision}}'**
  String scheduleSummaryAwaiting(int count);

  /// Interim Schedule summary: finished, canceled, rejected or expired items.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 past or canceled item} other{{count} past or canceled items}}'**
  String scheduleSummaryPast(int count);

  /// Bottom navigation tab label: Profile (account and settings).
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// Screen-reader label of a bottom navigation tab, e.g. 'Explore, tab, 2 of 4'. The screen reader adds 'selected' for the current tab.
  ///
  /// In en, this message translates to:
  /// **'{label}, tab, {position} of {count}'**
  String navTabA11y(String label, int position, int count);

  /// Temporary text on the Profile page until the account screens are built.
  ///
  /// In en, this message translates to:
  /// **'This screen will be built in the next phase.'**
  String get placeholderMessage;

  /// Title shown when a link points to a page that does not exist.
  ///
  /// In en, this message translates to:
  /// **'Page not found'**
  String get pageNotFoundTitle;

  /// Explanation shown when a link points to a page that does not exist.
  ///
  /// In en, this message translates to:
  /// **'This page doesn\'t exist or is no longer available.'**
  String get pageNotFoundBody;

  /// Button that returns to the Home tab from the page-not-found screen.
  ///
  /// In en, this message translates to:
  /// **'Go to Home'**
  String get goToHome;

  /// Label of the back button on pages opened above the tabs.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// Temporary title of the teacher profile page until it is built (S07).
  ///
  /// In en, this message translates to:
  /// **'Teacher profile'**
  String get teacherProfileTitle;

  /// Title of the center profile page (S08).
  ///
  /// In en, this message translates to:
  /// **'Center profile'**
  String get centerProfileTitle;

  /// Small label on demo listings (design system section 9).
  ///
  /// In en, this message translates to:
  /// **'Demo'**
  String get demoChip;

  /// Spoken at the end of a demo listing card label.
  ///
  /// In en, this message translates to:
  /// **'Demo listing.'**
  String get demoListingA11y;

  /// Teaching location and meta-row text for online classes.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get online;

  /// Subtitle of the Online option in the location sheet.
  ///
  /// In en, this message translates to:
  /// **'Classes held online'**
  String get onlineSubtitle;

  /// Teaching mode: classes at a branch.
  ///
  /// In en, this message translates to:
  /// **'In-person'**
  String get modeInPerson;

  /// Teaching mode: online classes.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get modeOnline;

  /// Teaching mode when a teacher has both kinds of matching classes.
  ///
  /// In en, this message translates to:
  /// **'In-person & Online'**
  String get modeBoth;

  /// Spoken version of the combined teaching mode.
  ///
  /// In en, this message translates to:
  /// **'In-person and Online'**
  String get modeBothA11y;

  /// Price amount part, e.g. EGP 1,250. The unit is a separate string so lines break only between them.
  ///
  /// In en, this message translates to:
  /// **'EGP {amount}'**
  String priceAmount(String amount);

  /// Price amount part with From, shown when prices differ.
  ///
  /// In en, this message translates to:
  /// **'From EGP {amount}'**
  String priceAmountFrom(String amount);

  /// Price unit: per class session.
  ///
  /// In en, this message translates to:
  /// **'/ session'**
  String get priceUnitSession;

  /// Price unit: per month.
  ///
  /// In en, this message translates to:
  /// **'/ month'**
  String get priceUnitMonth;

  /// Spoken price per session.
  ///
  /// In en, this message translates to:
  /// **'{amount} Egyptian pounds per session'**
  String priceA11ySession(String amount);

  /// Spoken price per session when prices differ.
  ///
  /// In en, this message translates to:
  /// **'from {amount} Egyptian pounds per session'**
  String priceA11yFromSession(String amount);

  /// Spoken price per month.
  ///
  /// In en, this message translates to:
  /// **'{amount} Egyptian pounds per month'**
  String priceA11yMonth(String amount);

  /// Spoken price per month when prices differ.
  ///
  /// In en, this message translates to:
  /// **'from {amount} Egyptian pounds per month'**
  String priceA11yFromMonth(String amount);

  /// Spoken label of the price banner (per session).
  ///
  /// In en, this message translates to:
  /// **'Price: {amount} Egyptian pounds per session'**
  String priceBannerA11ySession(String amount);

  /// Spoken label of the price banner (per month).
  ///
  /// In en, this message translates to:
  /// **'Price: {amount} Egyptian pounds per month'**
  String priceBannerA11yMonth(String amount);

  /// An area with its governorate, e.g. Shoubra, Cairo.
  ///
  /// In en, this message translates to:
  /// **'{area}, {governorate}'**
  String areaLabel(String area, String governorate);

  /// An area followed by how many other areas the listing also covers.
  ///
  /// In en, this message translates to:
  /// **'{area} · +{count} more'**
  String areaMore(String area, int count);

  /// Spoken version of the area with more areas.
  ///
  /// In en, this message translates to:
  /// **'{area} and {count} more'**
  String areaMoreA11y(String area, int count);

  /// Number of branches of a center.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 branch} other{{count} branches}}'**
  String branchCount(int count);

  /// Name shown for a branch entered with the same name as its center.
  ///
  /// In en, this message translates to:
  /// **'{area} branch'**
  String branchInArea(String area);

  /// The branch shown on a center card with the number of branches.
  ///
  /// In en, this message translates to:
  /// **'{branch} · {count} branches'**
  String centerBranchCount(String branch, int count);

  /// A short list of subjects followed by how many more there are.
  ///
  /// In en, this message translates to:
  /// **'{subjects} · +{count} more'**
  String moreSubjects(String subjects, int count);

  /// A single grade.
  ///
  /// In en, this message translates to:
  /// **'Secondary {level}'**
  String gradesOne(int level);

  /// Two grades.
  ///
  /// In en, this message translates to:
  /// **'Secondary {first} & {second}'**
  String gradesTwo(int first, int second);

  /// A consecutive range of three or more grades.
  ///
  /// In en, this message translates to:
  /// **'Secondary {first}–{last}'**
  String gradesRange(int first, int last);

  /// Several grades that are not consecutive; levels is a list like 1, 3, 5.
  ///
  /// In en, this message translates to:
  /// **'Secondary {levels}'**
  String gradesMany(String levels);

  /// Before noon.
  ///
  /// In en, this message translates to:
  /// **'AM'**
  String get timeAm;

  /// After noon.
  ///
  /// In en, this message translates to:
  /// **'PM'**
  String get timePm;

  /// A class time range inside one half of the day, e.g. 6:00–8:00 PM.
  ///
  /// In en, this message translates to:
  /// **'{start}–{end} {period}'**
  String timeRangeSamePeriod(String start, String end, String period);

  /// A class time range crossing noon, e.g. 11:00 AM–1:00 PM.
  ///
  /// In en, this message translates to:
  /// **'{start} {startPeriod}–{end} {endPeriod}'**
  String timeRangeDifferentPeriods(
    String start,
    String startPeriod,
    String end,
    String endPeriod,
  );

  /// A weekly class slot, e.g. Sunday · 6:00–8:00 PM.
  ///
  /// In en, this message translates to:
  /// **'{day} · {time}'**
  String slotLabel(String day, String time);

  /// Day of the week: Saturday.
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get weekdaySaturday;

  /// Day of the week: Sunday.
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get weekdaySunday;

  /// Day of the week: Monday.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get weekdayMonday;

  /// Day of the week: Tuesday.
  ///
  /// In en, this message translates to:
  /// **'Tuesday'**
  String get weekdayTuesday;

  /// Day of the week: Wednesday.
  ///
  /// In en, this message translates to:
  /// **'Wednesday'**
  String get weekdayWednesday;

  /// Day of the week: Thursday.
  ///
  /// In en, this message translates to:
  /// **'Thursday'**
  String get weekdayThursday;

  /// Day of the week: Friday.
  ///
  /// In en, this message translates to:
  /// **'Friday'**
  String get weekdayFriday;

  /// When information was last checked.
  ///
  /// In en, this message translates to:
  /// **'Last verified {date}'**
  String lastVerified(String date);

  /// Label of the teaching-location selector on the teacher profile.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get locationLabel;

  /// Spoken label of the location selector for a branch.
  ///
  /// In en, this message translates to:
  /// **'Location: {center}, {branch}. Double-tap to change.'**
  String locationA11y(String center, String branch);

  /// Spoken label of the location selector when Online is selected.
  ///
  /// In en, this message translates to:
  /// **'Location: Online. Double-tap to change.'**
  String get locationOnlineA11y;

  /// Title of the location sheet.
  ///
  /// In en, this message translates to:
  /// **'Choose a location'**
  String get chooseLocationTitle;

  /// Label of the close button of the location sheet.
  ///
  /// In en, this message translates to:
  /// **'Close location options'**
  String get closeLocationOptions;

  /// Label of the branch selector on the center profile.
  ///
  /// In en, this message translates to:
  /// **'Branch'**
  String get branchLabel;

  /// Spoken label of the branch selector.
  ///
  /// In en, this message translates to:
  /// **'Branch: {branch}. Double-tap to change.'**
  String branchA11y(String branch);

  /// Spoken label of the branch selector when no branch is selected.
  ///
  /// In en, this message translates to:
  /// **'Branch: none selected. Double-tap to choose a branch.'**
  String get branchNoneSelectedA11y;

  /// Title of the branch sheet.
  ///
  /// In en, this message translates to:
  /// **'Choose a branch'**
  String get chooseBranchTitle;

  /// Value shown in the branch selector when no branch is selected.
  ///
  /// In en, this message translates to:
  /// **'Choose a branch'**
  String get chooseBranchPlaceholder;

  /// Label of the close button of the branch sheet.
  ///
  /// In en, this message translates to:
  /// **'Close branch options'**
  String get closeBranchOptions;

  /// Spoken while teachers load.
  ///
  /// In en, this message translates to:
  /// **'Loading teachers'**
  String get loadingTeachersA11y;

  /// Spoken while centers load.
  ///
  /// In en, this message translates to:
  /// **'Loading centers'**
  String get loadingCentersA11y;

  /// A short date, e.g. 9 Nov 2026.
  ///
  /// In en, this message translates to:
  /// **'{day} {month} {year}'**
  String dateShort(int day, String month, int year);

  /// Abbreviated month name: Jan.
  ///
  /// In en, this message translates to:
  /// **'Jan'**
  String get monthJan;

  /// Abbreviated month name: Feb.
  ///
  /// In en, this message translates to:
  /// **'Feb'**
  String get monthFeb;

  /// Abbreviated month name: Mar.
  ///
  /// In en, this message translates to:
  /// **'Mar'**
  String get monthMar;

  /// Abbreviated month name: Apr.
  ///
  /// In en, this message translates to:
  /// **'Apr'**
  String get monthApr;

  /// Abbreviated month name: May.
  ///
  /// In en, this message translates to:
  /// **'May'**
  String get monthMay;

  /// Abbreviated month name: Jun.
  ///
  /// In en, this message translates to:
  /// **'Jun'**
  String get monthJun;

  /// Abbreviated month name: Jul.
  ///
  /// In en, this message translates to:
  /// **'Jul'**
  String get monthJul;

  /// Abbreviated month name: Aug.
  ///
  /// In en, this message translates to:
  /// **'Aug'**
  String get monthAug;

  /// Abbreviated month name: Sep.
  ///
  /// In en, this message translates to:
  /// **'Sep'**
  String get monthSep;

  /// Abbreviated month name: Oct.
  ///
  /// In en, this message translates to:
  /// **'Oct'**
  String get monthOct;

  /// Abbreviated month name: Nov.
  ///
  /// In en, this message translates to:
  /// **'Nov'**
  String get monthNov;

  /// Abbreviated month name: Dec.
  ///
  /// In en, this message translates to:
  /// **'Dec'**
  String get monthDec;

  /// Caption under the Home brand bar in demo builds, saying the listings are fictional.
  ///
  /// In en, this message translates to:
  /// **'Demo content'**
  String get demoContentCaption;

  /// Location selector text when no area is chosen yet.
  ///
  /// In en, this message translates to:
  /// **'Choose area'**
  String get homeAreaChoose;

  /// Spoken label of the Home location selector.
  ///
  /// In en, this message translates to:
  /// **'Area: {area}. Change area'**
  String homeAreaA11y(String area);

  /// Message after the student changes the area on Home.
  ///
  /// In en, this message translates to:
  /// **'Showing results for {area}'**
  String homeAreaChanged(String area);

  /// Title of the area picker sheet.
  ///
  /// In en, this message translates to:
  /// **'Choose area'**
  String get chooseAreaTitle;

  /// Heading of the governorate list in the location picker.
  ///
  /// In en, this message translates to:
  /// **'Governorates'**
  String get locationGovernorates;

  /// Heading of the area results while searching in the location picker.
  ///
  /// In en, this message translates to:
  /// **'Areas'**
  String get locationAreas;

  /// Button that goes back from one governorate's areas to the list of governorates.
  ///
  /// In en, this message translates to:
  /// **'All governorates'**
  String get locationAllGovernorates;

  /// The area in use, shown at the top of the location picker.
  ///
  /// In en, this message translates to:
  /// **'Selected: {place}'**
  String locationSelected(String place);

  /// How many areas a governorate offers.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 area} other{{count} areas}}'**
  String locationAreaCount(int count);

  /// Screen-reader label while the list of places loads.
  ///
  /// In en, this message translates to:
  /// **'Loading places'**
  String get locationLoading;

  /// Title when the list of areas is empty.
  ///
  /// In en, this message translates to:
  /// **'No areas yet'**
  String get locationEmptyTitle;

  /// Body when the list of areas is empty.
  ///
  /// In en, this message translates to:
  /// **'Areas appear here once they are added.'**
  String get locationEmptyBody;

  /// Notice when the list of places could not be refreshed.
  ///
  /// In en, this message translates to:
  /// **'Not connected. Showing the places saved on this device.'**
  String get locationSavedCopy;

  /// Returns from browsing another area to the student's own area.
  ///
  /// In en, this message translates to:
  /// **'Back to your saved area: {place}'**
  String locationSavedArea(String place);

  /// Heading of the subject shortcuts on Home.
  ///
  /// In en, this message translates to:
  /// **'Subjects'**
  String get subjectsHeading;

  /// Opens the grid of all subjects.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get viewAll;

  /// Screen-reader label of the View all link.
  ///
  /// In en, this message translates to:
  /// **'View all subjects'**
  String get viewAllSubjectsA11y;

  /// Title of the sheet with every subject.
  ///
  /// In en, this message translates to:
  /// **'All subjects'**
  String get allSubjectsTitle;

  /// Close button of the subject sheet.
  ///
  /// In en, this message translates to:
  /// **'Close subjects'**
  String get closeSubjects;

  /// Search field of the subject grid. Names are matched in English and Arabic.
  ///
  /// In en, this message translates to:
  /// **'Search subjects'**
  String get searchSubjectsHint;

  /// Shown when the subject search matches nothing.
  ///
  /// In en, this message translates to:
  /// **'No subject matches your search.'**
  String get noSubjectMatches;

  /// The subjects of the student's track in the subject grid.
  ///
  /// In en, this message translates to:
  /// **'Your subjects'**
  String get yourSubjects;

  /// Subjects outside the student's track in the subject grid.
  ///
  /// In en, this message translates to:
  /// **'Other subjects'**
  String get otherSubjects;

  /// Shown when there are no subjects at all.
  ///
  /// In en, this message translates to:
  /// **'No subjects yet'**
  String get noSubjectsYet;

  /// In the filters: also list subjects outside the student's track.
  ///
  /// In en, this message translates to:
  /// **'Show all subjects'**
  String get showAllSubjects;

  /// In the filters: back to the subjects of the student's track.
  ///
  /// In en, this message translates to:
  /// **'Show my subjects only'**
  String get showMySubjects;

  /// Empty state when a subject has no teachers anywhere.
  ///
  /// In en, this message translates to:
  /// **'No {subject} teachers yet'**
  String noSubjectTeachersTitle(String subject);

  /// Empty state when no center teaches a subject.
  ///
  /// In en, this message translates to:
  /// **'No centers teach {subject} yet'**
  String noSubjectCentersTitle(String subject);

  /// Body of the no-teachers-for-a-subject state.
  ///
  /// In en, this message translates to:
  /// **'They appear here once classes are published.'**
  String get noSubjectBody;

  /// Empty state when a subject has teachers, but not in this area.
  ///
  /// In en, this message translates to:
  /// **'No {subject} teachers in {area}'**
  String noSubjectInAreaTeachersTitle(String subject, String area);

  /// Empty state when centers teach a subject, but not in this area.
  ///
  /// In en, this message translates to:
  /// **'No centers teach {subject} in {area}'**
  String noSubjectInAreaCentersTitle(String subject, String area);

  /// Body of the subject-not-in-this-area state.
  ///
  /// In en, this message translates to:
  /// **'There are some in other areas.'**
  String get noSubjectInAreaBody;

  /// Label of the close button of the area picker sheet.
  ///
  /// In en, this message translates to:
  /// **'Close area options'**
  String get closeAreaOptions;

  /// Hint of the search field in a long list of areas. Names are matched in English and Arabic.
  ///
  /// In en, this message translates to:
  /// **'Search area or governorate'**
  String get searchAreasHint;

  /// Shown in the area picker when the search matches no area.
  ///
  /// In en, this message translates to:
  /// **'No area matches your search.'**
  String get noAreaMatches;

  /// Shown in place of the area list when no list of areas is available (not loaded yet and no saved copy), so nothing is invented.
  ///
  /// In en, this message translates to:
  /// **'The list of areas could not be loaded. Check your connection and try again.'**
  String get areasUnavailable;

  /// Marks the student's current area in the picker when an administrator has switched that area off. It still applies to them.
  ///
  /// In en, this message translates to:
  /// **'No longer offered'**
  String get areaNoLongerOffered;

  /// Hint of the search bar on Home and Explore.
  ///
  /// In en, this message translates to:
  /// **'Teacher, subject, or center'**
  String get searchPlaceholder;

  /// Shorter hint used when the full hint does not fit.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchPlaceholderShort;

  /// Spoken label of the Home search bar.
  ///
  /// In en, this message translates to:
  /// **'Search teachers, subjects, or centers'**
  String get searchA11y;

  /// Title of the teachers section on Home.
  ///
  /// In en, this message translates to:
  /// **'Explore teachers'**
  String get homeTeachersTitle;

  /// Title of the centers section on Home.
  ///
  /// In en, this message translates to:
  /// **'Explore centers'**
  String get homeCentersTitle;

  /// Link to the full list of a Home section.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll;

  /// Spoken label of the See all link of the teachers section.
  ///
  /// In en, this message translates to:
  /// **'See all teachers'**
  String get seeAllTeachersA11y;

  /// Spoken label of the See all link of the centers section.
  ///
  /// In en, this message translates to:
  /// **'See all centers'**
  String get seeAllCentersA11y;

  /// Title when no teachers are listed in the area.
  ///
  /// In en, this message translates to:
  /// **'No teachers listed in {area} yet'**
  String homeEmptyTeachersTitle(String area);

  /// Explanation when no teachers are listed in the area.
  ///
  /// In en, this message translates to:
  /// **'We\'re adding verified teachers. Try another area or explore all teachers.'**
  String get homeEmptyTeachersBody;

  /// Action that opens Explore without an area filter.
  ///
  /// In en, this message translates to:
  /// **'Explore all teachers'**
  String get homeEmptyTeachersAction;

  /// Title when no centers are listed in the area.
  ///
  /// In en, this message translates to:
  /// **'No centers listed in {area} yet'**
  String homeEmptyCentersTitle(String area);

  /// Explanation when no centers are listed in the area.
  ///
  /// In en, this message translates to:
  /// **'Try another area or explore all centers.'**
  String get homeEmptyCentersBody;

  /// Action that opens Explore Centers without an area filter.
  ///
  /// In en, this message translates to:
  /// **'Explore all centers'**
  String get homeEmptyCentersAction;

  /// Button that opens the area picker.
  ///
  /// In en, this message translates to:
  /// **'Change area'**
  String get homeChangeArea;

  /// Title of the prompt shown when no area is chosen.
  ///
  /// In en, this message translates to:
  /// **'Choose your area'**
  String get homeNoAreaTitle;

  /// Text of the prompt shown when no area is chosen.
  ///
  /// In en, this message translates to:
  /// **'Pick your area to see teachers and centers near you.'**
  String get homeNoAreaBody;

  /// Title of the error card of the teachers section.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load teachers'**
  String get homeErrorTeachers;

  /// Title of the error card of the centers section.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load centers'**
  String get homeErrorCenters;

  /// Button that repeats a failed request.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// Title of a full-page error.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorTitle;

  /// Text of the Home full-page error.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load your home page. Please try again.'**
  String get homeErrorBody;

  /// Title of the offline state.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline'**
  String get offlineTitle;

  /// Text of the offline state.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get offlineBody;

  /// Message when pull-to-refresh fails and earlier results stay.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh. Showing earlier results.'**
  String get refreshFailed;

  /// Page title of the Explore tab (S05).
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get exploreTitle;

  /// Explore segmented control: teachers.
  ///
  /// In en, this message translates to:
  /// **'Teachers'**
  String get tabTeachers;

  /// Explore segmented control: centers.
  ///
  /// In en, this message translates to:
  /// **'Centers'**
  String get tabCenters;

  /// Search field hint on the Centers tab of Explore.
  ///
  /// In en, this message translates to:
  /// **'Center, area, or subject'**
  String get searchPlaceholderCenters;

  /// Screen-reader label of the search field on the Centers tab.
  ///
  /// In en, this message translates to:
  /// **'Search centers, areas, or subjects'**
  String get searchA11yCenters;

  /// Clear button of the search field, and the action of the no-results-for-search state.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// Filter button label when no filter is active.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// Filter button label with the number of active filters.
  ///
  /// In en, this message translates to:
  /// **'Filter · {count}'**
  String filterCount(int count);

  /// Screen-reader label of the Filter button with active filters.
  ///
  /// In en, this message translates to:
  /// **'Filter, {count} active'**
  String filterCountA11y(int count);

  /// Sort button label.
  ///
  /// In en, this message translates to:
  /// **'Sort: {option}'**
  String sortLabel(String option);

  /// Screen-reader label of the Sort button.
  ///
  /// In en, this message translates to:
  /// **'Sort: {option}. Change sort order'**
  String sortA11y(String option);

  /// Screen-reader label of the remove button of an active filter chip.
  ///
  /// In en, this message translates to:
  /// **'Remove filter: {label}'**
  String removeFilterA11y(String label);

  /// Button that clears all filters back to their defaults.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// Results line on the Teachers tab.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 teacher} other{{count} teachers}} in {area} · {grade}'**
  String resultsTeachers(int count, String area, String grade);

  /// Results line on the Centers tab.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 center} other{{count} centers}} in {area} · {grade}'**
  String resultsCenters(int count, String area, String grade);

  /// Results line with a search.
  ///
  /// In en, this message translates to:
  /// **'{results} matching “{query}”'**
  String resultsMatching(String results, String query);

  /// Area choice and filter chip: no area restriction.
  ///
  /// In en, this message translates to:
  /// **'All areas'**
  String get allAreas;

  /// Area in the results line when no area is chosen.
  ///
  /// In en, this message translates to:
  /// **'all areas'**
  String get allAreasLower;

  /// Grade choice and filter chip: no grade restriction.
  ///
  /// In en, this message translates to:
  /// **'All grades'**
  String get allGrades;

  /// Grade in the results line when no grade is chosen.
  ///
  /// In en, this message translates to:
  /// **'all grades'**
  String get allGradesLower;

  /// Active filter chip for the maximum price per session.
  ///
  /// In en, this message translates to:
  /// **'Up to EGP {amount}'**
  String maxPriceChip(String amount);

  /// Title of the filter sheet.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filtersTitle;

  /// Screen-reader label of the close button of the filter sheet.
  ///
  /// In en, this message translates to:
  /// **'Close filters'**
  String get closeFilters;

  /// Filter sheet group title.
  ///
  /// In en, this message translates to:
  /// **'Subject'**
  String get filterGroupSubject;

  /// Filter sheet group title.
  ///
  /// In en, this message translates to:
  /// **'Grade'**
  String get filterGroupGrade;

  /// Filter sheet group title.
  ///
  /// In en, this message translates to:
  /// **'Area'**
  String get filterGroupArea;

  /// Filter sheet group title (teachers only).
  ///
  /// In en, this message translates to:
  /// **'Teaching mode'**
  String get filterGroupMode;

  /// Filter sheet group title (teachers only).
  ///
  /// In en, this message translates to:
  /// **'Max price per session'**
  String get filterGroupMaxPrice;

  /// Filter sheet group title.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get filterGroupDay;

  /// Max price option: no limit.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get priceAny;

  /// Note under the max price group of the filter sheet.
  ///
  /// In en, this message translates to:
  /// **'Applies to per-session prices. Classes priced per month are hidden while a max price is set.'**
  String get maxPriceNote;

  /// Primary button of the filter sheet on the Teachers tab.
  ///
  /// In en, this message translates to:
  /// **'Show {count, plural, =1{1 teacher} other{{count} teachers}}'**
  String showResultsTeachers(int count);

  /// Primary button of the filter sheet on the Centers tab.
  ///
  /// In en, this message translates to:
  /// **'Show {count, plural, =1{1 center} other{{count} centers}}'**
  String showResultsCenters(int count);

  /// Disabled primary button of the filter sheet when nothing matches.
  ///
  /// In en, this message translates to:
  /// **'No matching teachers'**
  String get noMatchingTeachers;

  /// Disabled primary button of the filter sheet when nothing matches.
  ///
  /// In en, this message translates to:
  /// **'No matching centers'**
  String get noMatchingCenters;

  /// Disabled primary button of the filter sheet while the count loads.
  ///
  /// In en, this message translates to:
  /// **'Counting…'**
  String get countingResults;

  /// Title of the sort sheet.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortTitle;

  /// Screen-reader label of the close button of the sort sheet.
  ///
  /// In en, this message translates to:
  /// **'Close sort options'**
  String get closeSort;

  /// Sort option.
  ///
  /// In en, this message translates to:
  /// **'Most relevant'**
  String get sortRelevant;

  /// Sort option (teachers).
  ///
  /// In en, this message translates to:
  /// **'Price: low to high'**
  String get sortPriceAsc;

  /// Sort option (teachers).
  ///
  /// In en, this message translates to:
  /// **'Price: high to low'**
  String get sortPriceDesc;

  /// Sort option.
  ///
  /// In en, this message translates to:
  /// **'Recently verified'**
  String get sortVerified;

  /// Sort option.
  ///
  /// In en, this message translates to:
  /// **'Name (A–Z)'**
  String get sortName;

  /// Screen-reader label while the next page of results loads.
  ///
  /// In en, this message translates to:
  /// **'Loading more results'**
  String get loadingMoreA11y;

  /// Title of the no-results-for-search state.
  ///
  /// In en, this message translates to:
  /// **'No results for “{query}”'**
  String noResultsSearchTitle(String query);

  /// Body of the no-results-for-search state.
  ///
  /// In en, this message translates to:
  /// **'Check the spelling or try a different subject.'**
  String get noResultsSearchBody;

  /// Title of the no-results-for-filters state.
  ///
  /// In en, this message translates to:
  /// **'No teachers match your filters'**
  String get noResultsFiltersTitleTeachers;

  /// Title of the no-results-for-filters state.
  ///
  /// In en, this message translates to:
  /// **'No centers match your filters'**
  String get noResultsFiltersTitleCenters;

  /// Body of the no-results-for-filters state.
  ///
  /// In en, this message translates to:
  /// **'Try removing a filter.'**
  String get noResultsFiltersBody;

  /// Action of the no-results-for-filters state.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// Title of the empty-area state.
  ///
  /// In en, this message translates to:
  /// **'No teachers listed in {area} yet'**
  String emptyAreaTitleTeachers(String area);

  /// Title of the empty-area state.
  ///
  /// In en, this message translates to:
  /// **'No centers listed in {area} yet'**
  String emptyAreaTitleCenters(String area);

  /// Body of the empty-area state.
  ///
  /// In en, this message translates to:
  /// **'We\'re adding verified listings. Try another area.'**
  String get emptyAreaBody;

  /// Action of the empty-area state.
  ///
  /// In en, this message translates to:
  /// **'Show all areas'**
  String get showAllAreas;

  /// Title of the error state on the Teachers tab.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load teachers'**
  String get errorLoadTeachers;

  /// Title of the error state on the Centers tab.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load centers'**
  String get errorLoadCenters;

  /// Body of the error states.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorBodyGeneric;

  /// Shown at the end of the list when the next page failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load more results.'**
  String get loadMoreError;

  /// Primary button of the filter sheet when the number of results could not be loaded.
  ///
  /// In en, this message translates to:
  /// **'Show results'**
  String get showResultsUnknown;

  /// Screen-reader label of the teacher photo.
  ///
  /// In en, this message translates to:
  /// **'Photo of {name}'**
  String teacherPhotoA11y(String name);

  /// Heading of the teacher description on the teacher profile.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutTitle;

  /// Heading of the locations section on the teacher profile.
  ///
  /// In en, this message translates to:
  /// **'Teaching locations'**
  String get locationsTitle;

  /// Heading of the locations section when the teacher has 2 or more locations.
  ///
  /// In en, this message translates to:
  /// **'Teaching locations ({count})'**
  String locationsTitleCount(int count);

  /// Line on the location card of a branch.
  ///
  /// In en, this message translates to:
  /// **'In-person classes'**
  String get inPersonClasses;

  /// Line on the location card of Online.
  ///
  /// In en, this message translates to:
  /// **'Online classes'**
  String get onlineClasses;

  /// Screen-reader label of the location card that opens the center profile.
  ///
  /// In en, this message translates to:
  /// **'Open {center}, {branch}'**
  String openCenterA11y(String center, String branch);

  /// Announced when the teaching location changes.
  ///
  /// In en, this message translates to:
  /// **'Showing schedule and price for {location}'**
  String locationChangedA11y(String location);

  /// Subheading of one class group when a location has several.
  ///
  /// In en, this message translates to:
  /// **'{group} · {grades}'**
  String offeringHeading(String group, String grades);

  /// Title of the state shown when a location has no current schedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule not available'**
  String get noScheduleTitle;

  /// Body of the no-schedule state.
  ///
  /// In en, this message translates to:
  /// **'The schedule for this location hasn\'t been confirmed yet.'**
  String get noScheduleBody;

  /// Shown in place of a price that is not verified.
  ///
  /// In en, this message translates to:
  /// **'Price not available'**
  String get priceUnavailable;

  /// When the schedule and every shown price were last verified.
  ///
  /// In en, this message translates to:
  /// **'Schedule and price last verified {date}'**
  String scheduleAndPriceVerified(String date);

  /// Primary action of the teacher profile.
  ///
  /// In en, this message translates to:
  /// **'Contact teacher'**
  String get contactTeacher;

  /// Primary action when the center handles inquiries for the teacher.
  ///
  /// In en, this message translates to:
  /// **'Contact center'**
  String get contactCenter;

  /// Secondary action of the teacher profile: opens the maps app.
  ///
  /// In en, this message translates to:
  /// **'Directions'**
  String get directions;

  /// Note above the actions when the center handles inquiries.
  ///
  /// In en, this message translates to:
  /// **'Inquiries for this location are handled by {center}. You won\'t be contacting the teacher directly.'**
  String centerHandlesInquiries(String center);

  /// Note shown when there is no way to contact the teacher or the center.
  ///
  /// In en, this message translates to:
  /// **'Contact details for this teacher aren\'t available yet.'**
  String get contactUnavailable;

  /// Note above the disabled actions of a demo teacher with directions.
  ///
  /// In en, this message translates to:
  /// **'Demo listing: contact and directions are disabled.'**
  String get demoNoteContactDirections;

  /// Note above the disabled action of a demo teacher without directions.
  ///
  /// In en, this message translates to:
  /// **'Demo listing: contact is disabled.'**
  String get demoNoteContact;

  /// Screen-reader label of the disabled contact button of a demo teacher.
  ///
  /// In en, this message translates to:
  /// **'Contact teacher, dimmed. Demo listing: contact is disabled.'**
  String get contactDisabledA11y;

  /// Screen-reader label of the disabled directions button of a demo teacher.
  ///
  /// In en, this message translates to:
  /// **'Directions, dimmed. Demo listing: directions are disabled.'**
  String get directionsDisabledA11y;

  /// Screen-reader label while the teacher profile loads.
  ///
  /// In en, this message translates to:
  /// **'Loading teacher profile'**
  String get loadingProfileA11y;

  /// Body of the profile error state.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load this profile. Please try again.'**
  String get profileErrorBody;

  /// Title shown when the teacher is not listed any more.
  ///
  /// In en, this message translates to:
  /// **'This teacher is no longer listed'**
  String get teacherNotListedTitle;

  /// Body of the teacher-not-listed state.
  ///
  /// In en, this message translates to:
  /// **'The listing may have been removed or is being updated.'**
  String get teacherNotListedBody;

  /// Action of the teacher-not-listed state.
  ///
  /// In en, this message translates to:
  /// **'Back to Explore'**
  String get backToExplore;

  /// Notice on the teacher profile when the location that was asked for is not listed any more.
  ///
  /// In en, this message translates to:
  /// **'This location is no longer available. Please choose another location.'**
  String get locationUnavailableNotice;

  /// Spoken label of the location selector when no location is selected.
  ///
  /// In en, this message translates to:
  /// **'Location: none selected. Double-tap to choose a location.'**
  String get locationNoneSelectedA11y;

  /// Screen-reader label of the center cover photo.
  ///
  /// In en, this message translates to:
  /// **'Photo of {center}'**
  String centerPhotoA11y(String center);

  /// Announced when the branch changes on the center profile.
  ///
  /// In en, this message translates to:
  /// **'Showing classes, teachers and schedule for {branch}'**
  String branchChangedA11y(String branch);

  /// Heading of the teachers section on the center profile.
  ///
  /// In en, this message translates to:
  /// **'Teachers at this branch'**
  String get teachersAtBranchTitle;

  /// Link that expands the teacher list in place.
  ///
  /// In en, this message translates to:
  /// **'See all ({count})'**
  String seeAllCount(int count);

  /// Screen-reader label of the See all link on the center profile.
  ///
  /// In en, this message translates to:
  /// **'See all {count} teachers at this branch'**
  String seeAllTeachersAtBranchA11y(int count);

  /// Link that collapses the expanded teacher list.
  ///
  /// In en, this message translates to:
  /// **'Show fewer'**
  String get showFewer;

  /// Screen-reader label of the Show fewer link.
  ///
  /// In en, this message translates to:
  /// **'Show fewer teachers'**
  String get showFewerTeachersA11y;

  /// Title of the state shown when a branch has no teachers.
  ///
  /// In en, this message translates to:
  /// **'No teachers listed at this branch yet'**
  String get noTeachersAtBranchTitle;

  /// Body of the no-teachers state.
  ///
  /// In en, this message translates to:
  /// **'We\'re adding verified teachers for this branch.'**
  String get noTeachersAtBranchBody;

  /// Heading of the weekly schedule on the center profile.
  ///
  /// In en, this message translates to:
  /// **'Weekly schedule'**
  String get weeklyScheduleTitle;

  /// Second line of a schedule tile.
  ///
  /// In en, this message translates to:
  /// **'{subject} · {teacher}'**
  String slotDetail(String subject, String teacher);

  /// Second line of a schedule tile when the teacher runs more than one group at the branch.
  ///
  /// In en, this message translates to:
  /// **'{subject} · {teacher} · {group}'**
  String slotDetailGroup(String subject, String teacher, String group);

  /// Title of the state shown when a branch has no current schedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule not available'**
  String get branchScheduleUnavailableTitle;

  /// Body of the no-schedule state of a branch.
  ///
  /// In en, this message translates to:
  /// **'The schedule for this branch hasn\'t been confirmed yet.'**
  String get branchScheduleUnavailableBody;

  /// When the information about a branch was last verified.
  ///
  /// In en, this message translates to:
  /// **'Branch information last verified {date}'**
  String branchLastVerified(String date);

  /// Note shown when nobody can be contacted for a branch.
  ///
  /// In en, this message translates to:
  /// **'Contact details for this branch aren\'t available yet.'**
  String get branchContactUnavailable;

  /// Screen-reader label of the disabled contact button of a demo center.
  ///
  /// In en, this message translates to:
  /// **'Contact center, {branch}, dimmed. Demo listing: contact is disabled.'**
  String contactCenterDisabledA11y(String branch);

  /// Screen-reader label of the disabled directions button of a demo branch.
  ///
  /// In en, this message translates to:
  /// **'Directions to {branch}, dimmed. Demo listing: directions are disabled.'**
  String branchDirectionsDisabledA11y(String branch);

  /// Notice when the branch that was asked for is not listed any more. It never names the branch.
  ///
  /// In en, this message translates to:
  /// **'This branch is no longer available. Please choose another branch.'**
  String get branchUnavailableNotice;

  /// Screen-reader label while the center profile loads.
  ///
  /// In en, this message translates to:
  /// **'Loading center profile'**
  String get loadingCenterA11y;

  /// Body of the center profile error state.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load this center. Please try again.'**
  String get centerErrorBody;

  /// Title shown when the center is not listed any more.
  ///
  /// In en, this message translates to:
  /// **'This center is no longer listed'**
  String get centerNotListedTitle;

  /// Body of the center-not-listed state.
  ///
  /// In en, this message translates to:
  /// **'The listing may have been removed or is being updated.'**
  String get centerNotListedBody;

  /// Title of the contact sheet when the recipient is the teacher.
  ///
  /// In en, this message translates to:
  /// **'Contact {name}'**
  String contactSheetTitle(String name);

  /// Title of the contact sheet when the recipient is a center (a center fallback on the teacher profile, or the center's main channels on the center profile).
  ///
  /// In en, this message translates to:
  /// **'Contact {center}'**
  String contactCenterSheetTitle(String center);

  /// Title of the contact sheet on the center profile when the recipient is the selected branch.
  ///
  /// In en, this message translates to:
  /// **'Contact {center} · {branch}'**
  String contactBranchSheetTitle(String center, String branch);

  /// Contact sheet row: opens the phone dialer with the number.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get contactCall;

  /// Contact sheet row: opens a WhatsApp chat with the number.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get contactWhatsApp;

  /// How a phone number is read by a screen reader: the plus sign, then the digits separated by spaces.
  ///
  /// In en, this message translates to:
  /// **'plus {digits}'**
  String contactNumberSpoken(String digits);

  /// Screen-reader label of a contact sheet row.
  ///
  /// In en, this message translates to:
  /// **'{action}, {number}'**
  String contactOptionA11y(String action, String number);

  /// Accessible name of the close button of the contact sheet.
  ///
  /// In en, this message translates to:
  /// **'Close contact options'**
  String get closeContactOptions;

  /// Snackbar when the phone could not hand a contact action to the application.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open {app}. Try another option.'**
  String couldntOpenApp(String app);

  /// Name of the phone dialer in the "Couldn't open {app}" message.
  ///
  /// In en, this message translates to:
  /// **'phone'**
  String get appNamePhone;

  /// Name of WhatsApp in the "Couldn't open {app}" message.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get appNameWhatsApp;

  /// Name of the maps application in the "Couldn't open {app}" message.
  ///
  /// In en, this message translates to:
  /// **'maps'**
  String get appNameMaps;

  /// Title of the first-run screen (onboarding).
  ///
  /// In en, this message translates to:
  /// **'Welcome to Thanawia'**
  String get onboardingTitle;

  /// Intro of onboarding. It mentions only grade and area: education system and track change no result.
  ///
  /// In en, this message translates to:
  /// **'Tell us about your studies. Your grade and area choose the teachers and centers you see first.'**
  String get onboardingIntro;

  /// Title of the screen where the student edits their study details, and of the Profile row that opens it.
  ///
  /// In en, this message translates to:
  /// **'Study preferences'**
  String get studyPreferencesTitle;

  /// Heading of the grade choice.
  ///
  /// In en, this message translates to:
  /// **'Grade'**
  String get gradeHeading;

  /// Heading of the education system choice.
  ///
  /// In en, this message translates to:
  /// **'Education system'**
  String get systemHeading;

  /// Heading of the academic track choice.
  ///
  /// In en, this message translates to:
  /// **'Academic track'**
  String get trackHeading;

  /// Heading of the area choice.
  ///
  /// In en, this message translates to:
  /// **'Area'**
  String get areaHeading;

  /// The status chip for a Secondary 1 student who has not chosen an education system. Not a third system.
  ///
  /// In en, this message translates to:
  /// **'Not decided yet'**
  String get systemNotDecidedYet;

  /// Caption under the education system choice.
  ///
  /// In en, this message translates to:
  /// **'You can change this later in Study preferences.'**
  String get systemChangeLaterCaption;

  /// Note shown where the track would be, when the grade has no tracks.
  ///
  /// In en, this message translates to:
  /// **'{grade} has no track to choose.'**
  String noTrackForGrade(String grade);

  /// Hint under the track choice after a change cleared the track.
  ///
  /// In en, this message translates to:
  /// **'Your track options changed. Choose your academic track.'**
  String get trackOptionsChangedHint;

  /// Screen-reader announcement when a change cleared the track.
  ///
  /// In en, this message translates to:
  /// **'Track options changed. Choose your academic track.'**
  String get trackOptionsChangedAnnouncement;

  /// Hint under the education system choice after a change of grade cleared "Not decided yet".
  ///
  /// In en, this message translates to:
  /// **'“Not decided yet” is only for Secondary 1. Choose your education system.'**
  String get systemClearedHint;

  /// Screen-reader announcement when a change of grade cleared "Not decided yet".
  ///
  /// In en, this message translates to:
  /// **'{grade} selected. “Not decided yet” is only for Secondary 1. Choose your education system.'**
  String systemClearedAnnouncement(String grade);

  /// Screen-reader announcement when a grade is chosen and nothing was cleared.
  ///
  /// In en, this message translates to:
  /// **'{grade} selected.'**
  String gradeSelectedAnnouncement(String grade);

  /// Study details form: the privacy line for a signed-in student, whose choices are stored with the account.
  ///
  /// In en, this message translates to:
  /// **'Your choices are saved with your account. No location permission is needed.'**
  String get privacyInAccount;

  /// Privacy line on the study details screens.
  ///
  /// In en, this message translates to:
  /// **'Your choices stay on this device. No location permission is needed.'**
  String get privacyOnDevice;

  /// Primary button of onboarding.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// Primary button of Study preferences.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChangesAction;

  /// Inline error when the grade is missing.
  ///
  /// In en, this message translates to:
  /// **'Choose your grade.'**
  String get errorChooseGrade;

  /// Inline error when the education system is missing.
  ///
  /// In en, this message translates to:
  /// **'Choose your education system.'**
  String get errorChooseSystem;

  /// Inline error when the academic track is missing.
  ///
  /// In en, this message translates to:
  /// **'Choose your academic track.'**
  String get errorChooseTrack;

  /// Inline error when the area is missing.
  ///
  /// In en, this message translates to:
  /// **'Choose your area.'**
  String get errorChooseArea;

  /// Banner when the saved details were partly invalid and the valid selections were kept.
  ///
  /// In en, this message translates to:
  /// **'Some of your saved details are no longer available. Please check them.'**
  String get savedDetailsInvalidBanner;

  /// Banner when the saved details could not be read at all.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t read your saved details. Please choose them again.'**
  String get savedDetailsUnreadableBanner;

  /// Snackbar after the student saves their study preferences.
  ///
  /// In en, this message translates to:
  /// **'Study preferences updated'**
  String get studyPreferencesUpdated;

  /// Snackbar when saving the study details failed.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t save your choices. Try again.'**
  String get studyPreferencesSaveFailed;

  /// In the Profile row summary, for a Secondary 1 student who has not decided.
  ///
  /// In en, this message translates to:
  /// **'Education system not decided'**
  String get profileRowUndecided;

  /// Screen-reader label of the study details skeleton.
  ///
  /// In en, this message translates to:
  /// **'Loading your study details'**
  String get loadingStudyA11y;

  /// Screen-reader label of the empty area selector.
  ///
  /// In en, this message translates to:
  /// **'Area: Choose area. Double-tap to choose.'**
  String get studyAreaA11yChoose;

  /// Screen-reader label of the area selector with an area chosen.
  ///
  /// In en, this message translates to:
  /// **'Area: {area}. Double-tap to change.'**
  String studyAreaA11yChange(String area);

  /// Title of the section listing each class (offering) at the selected branch.
  ///
  /// In en, this message translates to:
  /// **'Available classes'**
  String get availableClassesTitle;

  /// Screen-reader label of "See all" in the Available classes section.
  ///
  /// In en, this message translates to:
  /// **'See all {count} classes at this branch'**
  String seeAllClassesA11y(int count);

  /// Screen-reader label of "Show fewer" in the Available classes section.
  ///
  /// In en, this message translates to:
  /// **'Show fewer classes'**
  String get showFewerClassesA11y;

  /// Title of the empty state of Available classes.
  ///
  /// In en, this message translates to:
  /// **'No classes listed at this branch yet'**
  String get noClassesAtBranchTitle;

  /// Body of the empty state of Available classes.
  ///
  /// In en, this message translates to:
  /// **'We\'re adding verified classes for this branch.'**
  String get noClassesAtBranchBody;

  /// Screen-reader label of the opening-information row of a branch.
  ///
  /// In en, this message translates to:
  /// **'Opening information: {text}'**
  String openingInformationA11y(String text);

  /// Filter sheet: heading of the studies group (Phase 7A).
  ///
  /// In en, this message translates to:
  /// **'Your studies'**
  String get filterGroupStudies;

  /// Filter chip: only classes for the student's system, grade and track.
  ///
  /// In en, this message translates to:
  /// **'Classes for my studies'**
  String get studiesOnlyChip;

  /// Filter sheet: what the studies filter does.
  ///
  /// In en, this message translates to:
  /// **'Hides classes for another system, grade or track. Classes not classified yet stay.'**
  String get studiesOnlyNote;

  /// Class details: label of the class's education classification.
  ///
  /// In en, this message translates to:
  /// **'For'**
  String get classForLabel;

  /// Class details: the center has not classified this class.
  ///
  /// In en, this message translates to:
  /// **'Not classified yet'**
  String get classNotClassified;

  /// Class classification: open to every track.
  ///
  /// In en, this message translates to:
  /// **'All tracks'**
  String get classAllTracks;

  /// Class details: the class fits the student's system, grade and track.
  ///
  /// In en, this message translates to:
  /// **'Matches your studies'**
  String get classFitsStudies;

  /// Class details: the class is classified for other studies.
  ///
  /// In en, this message translates to:
  /// **'For another system, grade or track'**
  String get classOtherStudies;

  /// Price unit: for the whole course.
  ///
  /// In en, this message translates to:
  /// **'/ course'**
  String get priceUnitCourse;

  /// Spoken price per course.
  ///
  /// In en, this message translates to:
  /// **'{amount} Egyptian pounds per course'**
  String priceA11yCourse(String amount);

  /// Spoken price per course when prices differ.
  ///
  /// In en, this message translates to:
  /// **'from {amount} Egyptian pounds per course'**
  String priceA11yFromCourse(String amount);

  /// Spoken price banner (per course).
  ///
  /// In en, this message translates to:
  /// **'Price: {amount} Egyptian pounds per course'**
  String priceBannerA11yCourse(String amount);

  /// A teacher's own group, not at a center.
  ///
  /// In en, this message translates to:
  /// **'Private group'**
  String get privateGroup;

  /// Private group card.
  ///
  /// In en, this message translates to:
  /// **'The address is shared after your booking is confirmed'**
  String get privateGroupAddressNote;

  /// A hybrid class or place.
  ///
  /// In en, this message translates to:
  /// **'In person and online'**
  String get hybridClasses;

  /// Delivery mode.
  ///
  /// In en, this message translates to:
  /// **'In person'**
  String get deliveryInPerson;

  /// Delivery mode.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get deliveryOnline;

  /// Delivery mode.
  ///
  /// In en, this message translates to:
  /// **'Hybrid'**
  String get deliveryHybrid;

  /// The tool an online class uses.
  ///
  /// In en, this message translates to:
  /// **'Held on {platform}'**
  String onlinePlatformLine(String platform);

  /// Badge: Thanawia checked this teacher.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get teacherVerified;

  /// Profile subsection.
  ///
  /// In en, this message translates to:
  /// **'Experience'**
  String get teacherExperienceTitle;

  /// Profile subsection.
  ///
  /// In en, this message translates to:
  /// **'Qualifications'**
  String get teacherQualificationsTitle;

  /// Profile subsection.
  ///
  /// In en, this message translates to:
  /// **'Subjects'**
  String get teacherSubjectsTitle;

  /// Under experience and qualifications.
  ///
  /// In en, this message translates to:
  /// **'Provided by the teacher. Thanawia has not checked it.'**
  String get teacherOwnWords;

  /// Profile section.
  ///
  /// In en, this message translates to:
  /// **'Official links'**
  String get officialLinksTitle;

  /// Profile section.
  ///
  /// In en, this message translates to:
  /// **'Online learning platform'**
  String get learningPlatformTitle;

  /// Explains the external platform.
  ///
  /// In en, this message translates to:
  /// **'This is the teacher\'s own platform, outside Thanawia. Thanawia never asks for your password for it.'**
  String get learningPlatformBody;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Visit learning platform'**
  String get visitLearningPlatform;

  /// Spoken label of an external link.
  ///
  /// In en, this message translates to:
  /// **'{name}, opens {host} outside Thanawia'**
  String externalLinkA11y(String name, String host);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the link.'**
  String get couldntOpenLink;

  /// Link kind.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get linkWebsite;

  /// Link kind.
  ///
  /// In en, this message translates to:
  /// **'Facebook'**
  String get linkFacebook;

  /// Link kind.
  ///
  /// In en, this message translates to:
  /// **'Instagram'**
  String get linkInstagram;

  /// Link kind.
  ///
  /// In en, this message translates to:
  /// **'YouTube'**
  String get linkYouTube;

  /// Link kind.
  ///
  /// In en, this message translates to:
  /// **'TikTok'**
  String get linkTikTok;

  /// Link kind.
  ///
  /// In en, this message translates to:
  /// **'Professional WhatsApp'**
  String get linkWhatsApp;

  /// Link kind.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get linkOther;

  /// Link kind.
  ///
  /// In en, this message translates to:
  /// **'Learning platform'**
  String get linkLms;

  /// Profile section.
  ///
  /// In en, this message translates to:
  /// **'Classes'**
  String get classesTitle;

  /// Tab.
  ///
  /// In en, this message translates to:
  /// **'All classes'**
  String get classTabAll;

  /// Tab.
  ///
  /// In en, this message translates to:
  /// **'Educational centers'**
  String get classTabCenters;

  /// Tab.
  ///
  /// In en, this message translates to:
  /// **'Private groups'**
  String get classTabPrivate;

  /// Tab.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get classTabOnline;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
