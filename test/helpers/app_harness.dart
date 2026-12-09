import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/app.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/auth/auth_repository.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/group_directory_repository.dart';
import 'package:thanawia/data/booking/notifications_repository.dart';
import 'package:thanawia/data/booking/schedule_repository.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/books/books_repository.dart';
import 'package:thanawia/data/catalog/subject_scope.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_booking_providers.dart';
import 'package:thanawia/data/demo/demo_booking_repositories.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/demo/demo_books_repository.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/demo/demo_staff_repositories.dart';
import 'package:thanawia/data/demo/demo_ticket_repository.dart';
import 'package:thanawia/data/history/lifecycle_history.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/launch/external_launcher.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/subject.dart';
import 'package:thanawia/data/profile/account_profile_repository.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/registration/registration_repository.dart';
import 'package:thanawia/data/ticket/ticket_repository.dart';
import 'package:thanawia/routing/prototype_sections.dart';
import 'package:thanawia/routing/study_gate.dart';

import 'fake_external_launcher.dart';
import 'study_fixtures.dart';

/// The same wiring `bootstrap.dart` uses in debug builds: the demo repositories
/// and a fixed clock (17 Nov 2026, noon UTC), so results are deterministic.
///
/// **The first-run gate is held open** (`StudyGate.ready`) unless [realGate] is
/// set: most tests are about one screen and start with area-only or otherwise
/// partial preferences, which the real gate would send to onboarding. Tests of
/// the gate, onboarding and Study preferences pass `realGate: true`.
List<Override> demoOverrides({
  ListingsRepository? listings,
  ProfileRepository? profile,
  ExternalLauncher? launcher,
  bool demoContent = true,
  bool realGate = false,
  DemoBookingWorld? bookingWorld,
  ScheduleRepository? schedule,
  TicketRepository? tickets,
  Clock? clock,
  LifecycleHistoryRepository? history,
  bool prototypeSections = false,
  AuthRepository? accounts,
  bool subjectScope = false,
  BookingRepository Function(DemoBookingWorld world)? bookings,
}) {
  final theClock = clock ?? FixedClock(DateTime.utc(2026, 11, 17, 12));
  // The labelled local simulation of registration, booking and Schedule (Phase B):
  // in memory, sends nothing, one world behind the three Demo repositories.
  final world = bookingWorld ?? DemoBookingWorld(clock: theClock);
  return [
    prototypeSectionsProvider.overrideWithValue(prototypeSections),
    subjectScopeProvider.overrideWithValue(subjectScope),
    // Accounts: only when a test passes an auth repository. The student must
    // then sign in, exactly as in the app; their details come from the account.
    if (accounts != null) ...[
      authRepositoryProvider.overrideWithValue(accounts),
      authRequiredProvider.overrideWithValue(true),
      accountScopeProvider.overrideWith(
        (ref) => ref.watch(currentAccountProvider)?.id,
      ),
    ],
    clockProvider.overrideWithValue(theClock),
    listingsRepositoryProvider.overrideWithValue(
      listings ?? DemoListingsRepository(clock: theClock),
    ),
    profileRepositoryProvider.overrideWithValue(
      // A COMPLETE profile is an explicit fixture here, never an app default:
      // the running app starts empty and shows onboarding (S03 §13.1). With
      // accounts, the profile is the signed-in student's account.
      profile ??
          (accounts != null
              ? AccountProfileRepository(accounts)
              : DemoProfileRepository(initial: studentFixture())),
    ),
    demoDataActiveProvider.overrideWithValue(demoContent),
    demoBookingWorldProvider.overrideWithValue(world),
    registrationRepositoryProvider.overrideWithValue(
      DemoRegistrationRepository(world),
    ),
    bookingRepositoryProvider.overrideWithValue(
      bookings?.call(world) ?? DemoBookingRepository(world),
    ),
    scheduleRepositoryProvider.overrideWithValue(
      schedule ?? DemoScheduleRepository(world),
    ),
    ticketRepositoryProvider.overrideWithValue(
      tickets ?? DemoTicketRepository(world),
    ),
    groupDirectoryRepositoryProvider.overrideWithValue(
      DemoGroupDirectoryRepository(world),
    ),
    notificationsRepositoryProvider.overrideWithValue(
      DemoNotificationsRepository(world),
    ),
    staffRepositoryProvider.overrideWithValue(DemoStaffRepository(world)),
    lifecycleHistoryRepositoryProvider.overrideWithValue(
      history ?? const NoLifecycleHistoryRepository(),
    ),
    booksRepositoryProvider.overrideWithValue(const DemoBooksRepository()),
    if (!realGate) studyGateProvider.overrideWithValue(StudyGate.ready),
    // A recording fake: no test ever opens a dialer, WhatsApp or maps.
    externalLauncherProvider.overrideWithValue(
      launcher ?? FakeExternalLauncher(),
    ),
  ];
}

/// Starts the whole app on the demo data (or the given overrides) and settles.
Future<ProviderContainer> startThanawia(
  WidgetTester tester, {
  List<Override>? overrides,
  bool settle = true,
}) async {
  final container = ProviderContainer(overrides: overrides ?? demoOverrides());
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const ThanawiaApp()),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    // For tests of loading states, where skeletons animate forever.
    await tester.pump(const Duration(milliseconds: 50));
  }
  return container;
}

/// A listings repository that behaves like [base] but can fail selected
/// requests or hold them back, to test Home's loading, error and offline
/// states.
class ConfigurableListings implements ListingsRepository {
  ConfigurableListings(
    this.base, {
    this.teachersFailure,
    this.centersFailure,
    this.referenceFailure,
  });

  final ListingsRepository base;

  /// Searching teachers fails with this, while set.
  Failure? teachersFailure;
  Failure? centersFailure;

  /// Listing subjects and areas fails with this, while set.
  Failure? referenceFailure;

  /// While set, teacher and center searches wait for it to complete.
  Future<void>? hold;

  /// Searches for a page starting at this offset or later fail (to test the
  /// "Couldn't load more results." row), while set.
  int? failFromOffset;

  /// Loading a teacher profile fails with this, while set.
  Failure? profileFailure;

  /// How many teacher profiles were asked for.
  int profileRequests = 0;

  /// Loading a center profile fails with this, while set.
  Failure? centerProfileFailure;

  /// How many center profiles were asked for.
  int centerProfileRequests = 0;

  /// Every search made so far, to check what a screen asked for.
  final List<TeacherSearch> teacherRequests = [];
  final List<CenterSearch> centerRequests = [];

  @override
  Future<Result<List<Subject>>> subjects() async =>
      referenceFailure != null ? Err(referenceFailure!) : base.subjects();

  @override
  Future<Result<List<Area>>> areas() async =>
      referenceFailure != null ? Err(referenceFailure!) : base.areas();

  @override
  Future<Result<Map<AcademicTrackId, Set<SubjectId>>?>> trackSubjects() async =>
      referenceFailure != null ? Err(referenceFailure!) : base.trackSubjects();

  @override
  Future<Result<List<Grade>>> grades() async =>
      referenceFailure != null ? Err(referenceFailure!) : base.grades();

  @override
  Future<Result<ListingPage<TeacherSummary>>> searchTeachers(
    TeacherSearch search,
  ) async {
    teacherRequests.add(search);
    await hold;
    final failure = teachersFailure ?? _pageFailure(search.page);
    return failure != null ? Err(failure) : base.searchTeachers(search);
  }

  @override
  Future<Result<ListingPage<CenterSummary>>> searchCenters(
    CenterSearch search,
  ) async {
    centerRequests.add(search);
    await hold;
    final failure = centersFailure ?? _pageFailure(search.page);
    return failure != null ? Err(failure) : base.searchCenters(search);
  }

  Failure? _pageFailure(PageRequest page) {
    final from = failFromOffset;
    return from != null && page.offset >= from
        ? const UnexpectedFailure('page')
        : null;
  }

  @override
  Future<Result<TeacherProfile>> teacherProfile(TeacherId id) async {
    profileRequests++;
    await hold;
    final failure = profileFailure;
    return failure != null ? Err(failure) : base.teacherProfile(id);
  }

  @override
  Future<Result<CenterProfile>> centerProfile(CenterId id) async {
    centerProfileRequests++;
    await hold;
    final failure = centerProfileFailure;
    return failure != null ? Err(failure) : base.centerProfile(id);
  }
}

/// A [DemoListingsRepository] on the fixed clock. Pass [subjects] to change
/// the subject catalog (to test how screens cope with other lists); it must
/// keep the four subjects the approved offerings refer to.
DemoListingsRepository demoListings({List<Subject>? subjects}) =>
    DemoListingsRepository(
      clock: FixedClock(DateTime.utc(2026, 11, 17, 12)),
      data: subjects == null
          ? null
          : approvedDemoData().copyWith(subjects: subjects),
    );
