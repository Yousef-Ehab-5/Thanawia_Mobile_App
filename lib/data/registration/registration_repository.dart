import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_rules.dart';

/// Reads and changes **the signed-in student's own** registrations (R3).
///
/// An interface with a `Demo…` implementation now (a clearly labelled local
/// simulation) and a `Supabase…` implementation later (step B7), which must pass
/// the same contract tests. The student is the account holder: there is no
/// student argument, and nothing here can reach another student's records.
///
/// Refusals (not enabled, window closed, duplicate, limit reached, stale
/// version, invalid form) are **normal outcomes inside `Ok`**; `Err` is for
/// infrastructure problems only.
abstract interface class RegistrationRepository {
  /// What the Center profile and the flows need about [centerId] now: the
  /// center's settings for the current year, the student's active and latest
  /// registration, the submission allowance and any open retry request.
  /// `NotFoundFailure` when the center takes no registrations at all.
  Future<Result<RegistrationOverview>> overview(CenterId centerId);

  /// All of the student's registrations, newest first.
  Future<Result<List<Registration>>> mine();

  /// One of the student's registrations (`NotFoundFailure` otherwise).
  Future<Result<Registration>> get(RegistrationId id);

  /// Submits a registration: it becomes **pending**, never confirmed.
  Future<Result<RegistrationOutcome>> submit(RegistrationSubmission submission);

  /// Edits a pending application: a new version, status still pending.
  Future<Result<RegistrationOutcome>> edit(
    RegistrationId id,
    RegistrationForm form,
  );

  /// Answers "return for correction": a new version and the flag cleared.
  Future<Result<RegistrationOutcome>> resubmitForReview(
    RegistrationId id,
    RegistrationForm form,
  );

  /// Edits contact fields of a confirmed registration (a new version).
  Future<Result<RegistrationOutcome>> updateContact(
    RegistrationId id,
    ContactDetails details,
  );

  /// Asks staff to correct name, grade, system or track after confirmation.
  Future<Result<CorrectionRequestOutcome>> requestCorrection(
    RegistrationId id,
    RegistrationForm proposed,
    String note,
  );

  /// Cancels a pending or confirmed registration; its bookings are canceled
  /// with it.
  Future<Result<RegistrationOutcome>> cancel(RegistrationId id);

  /// Asks the center to allow another submission after the limit was reached
  /// (the staff-assisted retry, RB-21).
  Future<Result<RetryRequestOutcome>> requestRetry(
    CenterId centerId, {
    String? message,
  });
}

/// What a student may change in a confirmed registration directly. `null`
/// leaves a field as it is.
final class ContactDetails with ValueEquality {
  const ContactDetails({
    this.guardianName,
    this.guardianPhone,
    this.studentPhone,
    this.school,
    this.note,
  });

  final String? guardianName;
  final String? guardianPhone;
  final String? studentPhone;
  final String? school;
  final String? note;

  @override
  List<Object?> get props => [
    guardianName,
    guardianPhone,
    studentPhone,
    school,
    note,
  ];
}

/// The student's standing at one center (R1 card, R3 entry).
final class RegistrationOverview with ValueEquality {
  const RegistrationOverview({
    required this.policy,
    required this.allowance,
    this.active,
    this.latest,
    this.retryRequest,
  });

  final RegistrationPolicy policy;

  /// The pending or confirmed registration for the current year, if any.
  final Registration? active;

  /// The newest registration for the current year (any status), if any.
  final Registration? latest;
  final SubmissionAllowance allowance;

  /// An open retry request, if the student asked for another submission.
  final RetryRequest? retryRequest;

  @override
  List<Object?> get props => [policy, active, latest, allowance, retryRequest];
}

/// The result of asking for a correction after confirmation.
sealed class CorrectionRequestOutcome with ValueEquality {
  const CorrectionRequestOutcome();
}

final class CorrectionRequested extends CorrectionRequestOutcome {
  const CorrectionRequested(this.request);

  final CorrectionRequest request;

  @override
  List<Object?> get props => [request];
}

final class CorrectionRefused extends CorrectionRequestOutcome {
  const CorrectionRefused(this.reason, {this.issues = const []});

  final RegistrationRefusal reason;
  final List<FormIssue> issues;

  @override
  List<Object?> get props => [reason, issues];
}

/// Why a retry request was refused.
enum RetryRefusal {
  /// The student still has submissions left: nothing to ask for.
  notNeeded,
  centerNotEnabled,
  windowClosed,

  /// A pending or confirmed registration already exists.
  alreadyActive,
}

/// The result of asking the center to allow another submission.
sealed class RetryRequestOutcome with ValueEquality {
  const RetryRequestOutcome();
}

final class RetryRequested extends RetryRequestOutcome {
  const RetryRequested(this.request);

  final RetryRequest request;

  @override
  List<Object?> get props => [request];
}

final class RetryRefused extends RetryRequestOutcome {
  const RetryRefused(this.reason);

  final RetryRefusal reason;

  @override
  List<Object?> get props => [reason];
}

/// The registration repository. Throws until `bootstrap.dart` (or a test)
/// overrides it, so nothing can silently use a default (ADR-001).
final registrationRepositoryProvider = Provider<RegistrationRepository>(
  (ref) => throw UnimplementedError(
    'registrationRepositoryProvider must be overridden in bootstrap.dart or '
    'in the test.',
  ),
);
