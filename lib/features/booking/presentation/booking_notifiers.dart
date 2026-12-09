import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/booking/class_access_repository.dart';
import 'package:thanawia/data/booking/conflict_rules.dart';
import 'package:thanawia/data/booking/group_directory_repository.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/history/lifecycle_history.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/group_summary.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/display/history_lines.dart';

// ---------------------------------------------------------------------------
// The teacher's "Book a class" section (R2, prototype).
// ---------------------------------------------------------------------------

/// A group with what it offers now.
final class GroupOption with ValueEquality {
  const GroupOption({required this.summary, required this.info});

  final GroupSummary summary;
  final GroupBookingInfo info;

  OfferingId get id => summary.groupId;

  /// Whether the group can take a booking request at all.
  bool get bookable => info.config.bookable;

  /// Periods a student can request now.
  Iterable<PeriodOffer> get requestable =>
      info.offers.where((o) => o.canRequest);

  @override
  List<Object?> get props => [summary, info];
}

sealed class TeacherBookingState {
  const TeacherBookingState();
}

final class TeacherBookingLoading extends TeacherBookingState {
  const TeacherBookingLoading();
}

final class TeacherBookingFailed extends TeacherBookingState {
  const TeacherBookingFailed();
}

final class TeacherBookingLoaded extends TeacherBookingState {
  const TeacherBookingLoaded({
    required this.groups,
    required this.online,
    this.groupId,
    this.periodId,
  });

  final List<GroupOption> groups;

  /// The selected format.
  final bool online;
  final OfferingId? groupId;
  final PeriodId? periodId;

  List<GroupOption> get inFormat => [
    for (final g in groups)
      if (g.summary.isOnline == online) g,
  ];

  bool get hasInPerson => groups.any((g) => !g.summary.isOnline);
  bool get hasOnline => groups.any((g) => g.summary.isOnline);

  GroupOption? get selectedGroup {
    for (final g in inFormat) {
      if (g.id == groupId) return g;
    }
    return null;
  }

  PeriodOffer? get selectedPeriod {
    final group = selectedGroup;
    if (group == null) return null;
    for (final o in group.info.offers) {
      if (o.period.id == periodId) return o;
    }
    return null;
  }

  TeacherBookingLoaded copyWith({
    List<GroupOption>? groups,
    bool? online,
    OfferingId? groupId,
    PeriodId? periodId,
    bool clearSelection = false,
    bool clearPeriod = false,
  }) => TeacherBookingLoaded(
    groups: groups ?? this.groups,
    online: online ?? this.online,
    groupId: clearSelection ? null : (groupId ?? this.groupId),
    periodId: clearSelection || clearPeriod
        ? null
        : (periodId ?? this.periodId),
  );
}

/// Which teacher's classes to show, and which group to preselect (from a
/// center's "Select class").
final class TeacherBookingRequest with ValueEquality {
  const TeacherBookingRequest(this.teacherId, [this.groupId]);

  final TeacherId teacherId;
  final OfferingId? groupId;

  @override
  List<Object?> get props => [teacherId, groupId];
}

final teacherBookingProvider = NotifierProvider.autoDispose
    .family<TeacherBookingNotifier, TeacherBookingState, TeacherBookingRequest>(
      TeacherBookingNotifier.new,
    );

/// Loads a teacher's groups with their periods and seats and owns the choice
/// of format, group and period. Switching format or group clears the period.
class TeacherBookingNotifier extends Notifier<TeacherBookingState> {
  TeacherBookingNotifier(this.request);

  final TeacherBookingRequest request;
  TeacherId get teacherId => request.teacherId;

  /// A change anywhere in the app rebuilds this notifier (every minute while
  /// live updates are not connected). What is on screen stays while it reads
  /// again, so the student's choice survives and the page does not jump.
  @override
  TeacherBookingState build() {
    ref.watch(dataRevisionProvider);
    final shown = stateOrNull;
    unawaited(_load());
    return shown is TeacherBookingLoaded
        ? shown
        : const TeacherBookingLoading();
  }

  Future<void> retry() async {
    state = const TeacherBookingLoading();
    await _load();
  }

  Future<void> _load() async {
    // Read once, before any wait (the notifier may be disposed meanwhile).
    final repo = ref.read(bookingRepositoryProvider);
    final directory = await ref
        .read(groupDirectoryRepositoryProvider)
        .forTeacher(teacherId);
    if (directory is Err<List<GroupSummary>>) {
      // A background read that fails keeps what is already shown.
      if (ref.mounted && state is! TeacherBookingLoaded) {
        state = const TeacherBookingFailed();
      }
      return;
    }
    final summaries = (directory as Ok<List<GroupSummary>>).value;
    // Every group at once (in order): a real database answers each slowly.
    final infos = await Future.wait([
      for (final summary in summaries) repo.group(summary.groupId),
    ]);
    final options = <GroupOption>[
      for (final (i, summary) in summaries.indexed)
        if (infos[i] case Ok(:final value))
          GroupOption(summary: summary, info: value),
    ];
    if (!ref.mounted) return;
    final previous = state;
    final hasInPerson = options.any((g) => !g.summary.isOnline);
    if (previous is TeacherBookingLoaded) {
      // A choice that can no longer be requested is dropped.
      final group = [
        for (final o in options)
          if (o.id == previous.groupId && o.bookable) o,
      ].firstOrNull;
      state = TeacherBookingLoaded(
        groups: options,
        online: previous.online,
        groupId: group?.id,
        periodId:
            group != null &&
                group.requestable.any((o) => o.period.id == previous.periodId)
            ? previous.periodId
            : null,
      );
      return;
    }
    // First load: preselect the group the student chose at the center, if it
    // is still there and can take a booking.
    final wanted = request.groupId;
    GroupOption? preselected;
    for (final o in options) {
      if (o.id == wanted && o.bookable) preselected = o;
    }
    state = TeacherBookingLoaded(
      groups: options,
      online: preselected != null
          ? preselected.summary.isOnline
          : !hasInPerson && options.isNotEmpty,
      groupId: preselected?.id,
    );
  }

  void selectFormat({required bool online}) {
    final s = state;
    if (s is TeacherBookingLoaded && s.online != online) {
      state = s.copyWith(online: online, clearSelection: true);
    }
  }

  void selectGroup(OfferingId id) {
    final s = state;
    if (s is! TeacherBookingLoaded) return;
    state = s.groupId == id ? s : s.copyWith(groupId: id, clearPeriod: true);
  }

  void selectPeriod(PeriodId id) {
    final s = state;
    if (s is TeacherBookingLoaded) state = s.copyWith(periodId: id);
  }
}

// ---------------------------------------------------------------------------
// Review and request one period (R4, prototype).
// ---------------------------------------------------------------------------

final class BookingTarget with ValueEquality {
  const BookingTarget(this.groupId, this.periodId);

  final OfferingId groupId;
  final PeriodId periodId;

  @override
  List<Object?> get props => [groupId, periodId];
}

sealed class BookingReviewState {
  const BookingReviewState();
}

final class BookingReviewLoading extends BookingReviewState {
  const BookingReviewLoading();
}

final class BookingReviewFailed extends BookingReviewState {
  const BookingReviewFailed();
}

final class BookingReviewReady extends BookingReviewState {
  const BookingReviewReady({
    required this.summary,
    required this.info,
    required this.offer,
    this.conflicts = const [],
    this.conflictTitles = const {},
    this.submitting = false,
    this.message,
    this.requested,
  });

  final GroupSummary summary;
  final GroupBookingInfo info;
  final PeriodOffer offer;

  /// Clashes with the student's other classes: overlaps refuse the booking,
  /// back-to-back classes only warn.
  final List<SessionConflict> conflicts;

  /// Names of the classes the clashes are with, by booking.
  final Map<BookingId, String> conflictTitles;
  final bool submitting;
  final String? message;

  /// Set once the request was sent: the pending booking.
  final Booking? requested;

  /// The student must register first.
  bool get needsRegistration =>
      info.config.requiresRegistration &&
      (info.registrationGate == RegistrationGate.none ||
          info.registrationGate == RegistrationGate.rejected ||
          info.registrationGate == RegistrationGate.canceled);

  bool get hasOverlap => conflicts.any((c) => c.kind == ConflictKind.overlap);

  bool get hasBackToBack =>
      conflicts.any((c) => c.kind == ConflictKind.backToBack);

  BookingReviewReady copyWith({
    bool? submitting,
    String? message,
    bool clearMessage = false,
    Booking? requested,
  }) => BookingReviewReady(
    summary: summary,
    info: info,
    offer: offer,
    conflicts: conflicts,
    conflictTitles: conflictTitles,
    submitting: submitting ?? this.submitting,
    message: clearMessage ? null : (message ?? this.message),
    requested: requested ?? this.requested,
  );
}

final bookingReviewProvider = NotifierProvider.autoDispose
    .family<BookingReviewNotifier, BookingReviewState, BookingTarget>(
      BookingReviewNotifier.new,
    );

class BookingReviewNotifier extends Notifier<BookingReviewState> {
  BookingReviewNotifier(this.target);

  final BookingTarget target;
  late final String _key =
      'book-${ref.read(clockProvider).now().microsecondsSinceEpoch}';

  /// Kept here, not in the state, because a change anywhere in the app
  /// rebuilds this notifier (it reloads the seats) and must not lose it.
  Booking? _requested;
  String? _message;

  @override
  BookingReviewState build() {
    ref.watch(dataRevisionProvider);
    unawaited(_load());
    return const BookingReviewLoading();
  }

  Future<void> retry() async {
    state = const BookingReviewLoading();
    await _load();
  }

  Future<void> _load() async {
    // Read once, before any wait: this notifier can be rebuilt or disposed
    // while the database answers, and its ref is then no longer usable.
    final bookings = ref.read(bookingRepositoryProvider);
    final directory = ref.read(groupDirectoryRepositoryProvider);
    // The group, its name and the student's other bookings do not depend on
    // each other: ask for all three at once (measured 23 s on a slow EDGE
    // network when they were asked one after another). Repositories answer
    // with a Result and never throw, so awaiting them in turn is safe.
    final infoCall = bookings.group(target.groupId);
    final namesCall = directory.summaries([target.groupId]);
    final mineCall = bookings.mine();
    final info = await infoCall;
    final names = await namesCall;
    final mine = await mineCall;
    if (!ref.mounted) return;
    if (info is Ok<GroupBookingInfo> &&
        names is Ok<Map<OfferingId, GroupSummary>>) {
      final summary = names.value[target.groupId];
      PeriodOffer? offer;
      for (final o in info.value.offers) {
        if (o.period.id == target.periodId) offer = o;
      }
      if (summary != null && offer != null) {
        final (conflicts, titles) = await _conflicts(
          offer.period,
          mine,
          directory,
        );
        if (!ref.mounted) return;
        state = BookingReviewReady(
          summary: summary,
          info: info.value,
          offer: offer,
          conflicts: conflicts,
          conflictTitles: titles,
          requested: _requested,
          message: _message,
        );
        return;
      }
    }
    state = const BookingReviewFailed();
  }

  /// The clashes between this period and the student's other live bookings.
  Future<(List<SessionConflict>, Map<BookingId, String>)> _conflicts(
    BookingPeriod period,
    Result<List<BookingDetails>> mine,
    GroupDirectoryRepository directory,
  ) async {
    if (mine is! Ok<List<BookingDetails>>) {
      return (const <SessionConflict>[], const <BookingId, String>{});
    }
    final live = [
      for (final d in mine.value)
        if ((d.view == BookingView.awaiting ||
                d.view == BookingView.confirmed) &&
            d.booking.periodId != period.id)
          d,
    ];
    final conflicts = findConflicts(
      candidate: period.sessions,
      held: [for (final d in live) (d.booking.id, d.sessions)],
    );
    // Titles are needed only to name a clash.
    if (conflicts.isEmpty) return (conflicts, const <BookingId, String>{});
    final names = await directory.summaries([
      for (final d in live) d.booking.groupId,
    ]);
    final titles = <BookingId, String>{};
    if (names is Ok<Map<OfferingId, GroupSummary>>) {
      for (final d in live) {
        titles[d.booking.id] =
            names.value[d.booking.groupId]?.title ?? 'a class';
      }
    }
    return (conflicts, titles);
  }

  /// Requests the booking: it becomes **pending**, never confirmed.
  Future<void> request() async {
    final s = state;
    if (s is! BookingReviewReady || s.submitting || s.requested != null) {
      return;
    }
    _message = null;
    state = s.copyWith(submitting: true, clearMessage: true);
    final result = await ref
        .read(bookingRepositoryProvider)
        .request(
          BookingRequest(
            groupId: target.groupId,
            periodId: target.periodId,
            idempotencyKey: _key,
            expectedPrice: s.offer.period.price,
            expectedSessions: s.offer.period.sessionCount,
          ),
        );
    if (!ref.mounted) return;
    switch (result) {
      case Err():
        state = s.copyWith(
          submitting: false,
          message: 'We couldn\'t send your request. Please try again.',
        );
      case Ok(:final value):
        switch (value) {
          case BookingRequested(:final booking):
            _requested = booking;
            state = s.copyWith(submitting: false, requested: booking);
            ref.read(dataRevisionProvider.notifier).changed();
          case BookingRefused(:final reason):
            // Kept across the reload below, so the student reads why.
            _message = refusalText(reason);
            state = s.copyWith(submitting: false, message: _message);
            ref.read(dataRevisionProvider.notifier).changed();
        }
    }
  }
}

/// Plain words for a refused request.
String refusalText(BookingRefusal r) => switch (r) {
  BookingRefusal.noSeats =>
    'No seats are left through Thanawia for this period. The center may still '
        'have places: contact them.',
  BookingRefusal.alreadyBooked => 'You already have a booking for this period.',
  BookingRefusal.overlapping =>
    'You already have a booking in this group on overlapping dates.',
  BookingRefusal.timeConflict =>
    'This class meets at the same time as another class you have booked. '
        'Choose another group or period.',
  BookingRefusal.registrationRequired =>
    'Register at this center first, then book.',
  BookingRefusal.registrationNotApproved =>
    'Your registration was not approved, so you can\'t book here.',
  BookingRefusal.notOpenYet => 'Booking for this period isn\'t open yet.',
  BookingRefusal.joiningClosed ||
  BookingRefusal.periodEnded => 'Joining this period is closed.',
  BookingRefusal.closedByCenter => 'The center closed this period.',
  BookingRefusal.availabilityNotConfirmed =>
    'Seat availability isn\'t confirmed. Ask the center.',
  BookingRefusal.notEnabled => 'Booking isn\'t available for this class yet.',
  BookingRefusal.termsChanged =>
    'The price or the lectures of this package changed while you were '
        'reviewing it. Nothing was booked. Check the updated details below, '
        'then request again.',
  BookingRefusal.groupNotFound ||
  BookingRefusal.periodNotFound => 'This class is no longer listed.',
};

// ---------------------------------------------------------------------------
// One booking (R4/R5, prototype).
// ---------------------------------------------------------------------------

sealed class BookingDetailState {
  const BookingDetailState();
}

final class BookingDetailLoading extends BookingDetailState {
  const BookingDetailLoading();
}

final class BookingDetailFailed extends BookingDetailState {
  const BookingDetailFailed({required this.notFound});

  final bool notFound;
}

final class BookingDetailLoaded extends BookingDetailState {
  const BookingDetailLoaded({
    required this.details,
    required this.summary,
    this.busy = false,
    this.message,
    this.history,
  });

  final BookingDetails details;
  final GroupSummary? summary;
  final bool busy;
  final String? message;

  /// The server's history of this booking; null while it is not kept (the
  /// local simulation) or could not be read (the page still works).
  final HistoryView? history;
}

/// The venue, join link and payment instructions of a confirmed booking of a
/// teacher's own class; null for every other booking.
final bookingAccessProvider = FutureProvider.autoDispose
    .family<ClassAccess?, BookingId>(
      (ref, id) => ref.watch(classAccessProvider)(id),
      retry: (_, _) => null,
    );

final bookingDetailProvider = NotifierProvider.autoDispose
    .family<BookingDetailNotifier, BookingDetailState, BookingId>(
      BookingDetailNotifier.new,
    );

class BookingDetailNotifier extends Notifier<BookingDetailState> {
  BookingDetailNotifier(this.id);

  final BookingId id;

  @override
  BookingDetailState build() {
    ref.watch(dataRevisionProvider);
    unawaited(_load());
    return const BookingDetailLoading();
  }

  Future<void> retry() async {
    state = const BookingDetailLoading();
    await _load();
  }

  Future<void> _load() async {
    final directory = ref.read(groupDirectoryRepositoryProvider);
    final got = await ref.read(bookingRepositoryProvider).get(id);
    if (!ref.mounted) return;
    switch (got) {
      case Err(:final failure):
        state = BookingDetailFailed(notFound: failure is NotFoundFailure);
      case Ok(:final value):
        final names = await directory.summaries([value.booking.groupId]);
        final history = await ref
            .read(lifecycleHistoryRepositoryProvider)
            .history(HistoryEntity.booking, id.value);
        if (!ref.mounted) return;
        state = BookingDetailLoaded(
          details: value,
          summary: names is Ok<Map<OfferingId, GroupSummary>>
              ? names.value[value.booking.groupId]
              : null,
          history: switch (history) {
            Ok(:final value) => historyView(value),
            Err() => null,
          },
        );
    }
  }

  /// Cancels in the app where the rules allow it.
  Future<void> cancel() async {
    final s = state;
    if (s is! BookingDetailLoaded || s.busy) return;
    state = BookingDetailLoaded(
      details: s.details,
      summary: s.summary,
      busy: true,
      history: s.history,
    );
    final result = await ref.read(bookingRepositoryProvider).cancel(id);
    if (!ref.mounted) return;
    switch (result) {
      case Ok(value: BookingCanceled()):
        ref.read(dataRevisionProvider.notifier).changed();
      case Ok(value: CancelRefused(:final decision)):
        state = BookingDetailLoaded(
          details: s.details,
          summary: s.summary,
          history: s.history,
          message: switch (decision) {
            ContactCenterToCancel(:final reason) =>
              reason == ContactReason.periodStarted
                  ? 'This period has started. Contact the center to cancel.'
                  : 'The cancellation deadline has passed. Contact the center '
                        'to cancel.',
            _ => 'This booking can\'t be canceled.',
          },
        );
      case _:
        state = BookingDetailLoaded(
          details: s.details,
          summary: s.summary,
          history: s.history,
          message: 'We couldn\'t cancel it. Please try again.',
        );
    }
  }
}
