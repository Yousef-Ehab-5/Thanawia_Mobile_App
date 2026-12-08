import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia_dashboard_kit/class_catalog.dart';

// Immutable values of the Admin Dashboard (the answers of the admin server
// functions of migration 17, mapped in admin_rows.dart). Counts and statuses
// are the server's; the dashboard derives only rates and labels from them.

/// Who is signed in, as the server sees it (admin_whoami).
final class AdminIdentity with ValueEquality {
  const AdminIdentity({
    required this.isAdmin,
    required this.isOwner,
    required this.email,
  });

  const AdminIdentity.none() : isAdmin = false, isOwner = false, email = null;

  final bool isAdmin;

  /// Platform owner (true) or administrator staff (false).
  final bool isOwner;
  final String? email;

  String get levelLabel => isOwner ? 'Platform owner' : 'Administrator staff';

  @override
  List<Object?> get props => [isAdmin, isOwner, email];
}

/// The two-step verification state of the session (Supabase Auth MFA).
final class MfaStatus with ValueEquality {
  const MfaStatus({required this.verifiedFactorId, required this.aal2});

  /// The verified authenticator app factor, if one was set up.
  final String? verifiedFactorId;

  /// The session has passed two-step verification.
  final bool aal2;

  @override
  List<Object?> get props => [verifiedFactorId, aal2];
}

/// A new authenticator app factor waiting for its first code.
final class TotpEnrollment with ValueEquality {
  const TotpEnrollment({
    required this.factorId,
    required this.secret,
    required this.uri,
  });

  final String factorId;

  /// The key to type into the authenticator app (shown once, never stored).
  final String secret;

  /// The otpauth:// address the app can read.
  final String uri;

  @override
  List<Object?> get props => [factorId, secret, uri];
}

/// The outcome of a change, with the sentence to show.
final class ActionResult with ValueEquality {
  const ActionResult(this.ok, this.message, {this.id});

  final bool ok;
  final String message;
  final String? id;

  @override
  List<Object?> get props => [ok, message, id];
}

/// A page of a server list and the total that matches the filters.
final class PageOf<T> with ValueEquality {
  const PageOf(this.total, this.rows);

  final int total;
  final List<T> rows;

  @override
  List<Object?> get props => [total, rows];
}

/// The overview figures, by their server names (see [Metric]).
final class Metrics with ValueEquality {
  const Metrics(this._values);

  final Map<String, int> _values;

  int of(Metric m) => _values[m.key] ?? 0;

  @override
  List<Object?> get props => [for (final m in Metric.values) of(m)];
}

/// Every overview figure, with the definition shown beside it.
enum Metric {
  studentAccounts(
    'student_accounts',
    'Student accounts',
    'Accounts with a student profile and no center, teacher or admin role.',
  ),
  studentsSignedIn30(
    'students_signed_in_30_days',
    'Signed in (30 days)',
    'Student accounts that signed in during the last 30 days.',
  ),
  studentsActive(
    'students_active',
    'Students with a place',
    'Students with a confirmed booking in a period that has not ended.',
  ),
  teachers('teachers', 'Teachers', 'All teacher records, any status.'),
  teachersListed(
    'teachers_listed',
    'Teachers listed',
    'Teacher records students can see.',
  ),
  teachersLinked(
    'teachers_linked',
    'Teachers with an account',
    'Teacher records linked to a teacher account.',
  ),
  centers('centers', 'Centers', 'All center records, any status.'),
  centersListed(
    'centers_listed',
    'Centers listed',
    'Centers students can see.',
  ),
  centersSuspended(
    'centers_suspended',
    'Centers suspended',
    'Hidden from students; no new booking requests.',
  ),
  branches('branches', 'Branches', 'All branches, any status.'),
  branchesListed(
    'branches_listed',
    'Branches listed',
    'Branches students can see.',
  ),
  classesListed(
    'classes_listed',
    'Classes listed',
    'Groups students can see (any center).',
  ),
  registrationsPending(
    'registrations_pending',
    'Registrations waiting',
    'Center registrations waiting for the center\'s decision.',
  ),
  registrationsConfirmed(
    'registrations_confirmed',
    'Registrations confirmed',
    'Center registrations the center confirmed.',
  ),
  bookingsWaiting(
    'bookings_waiting',
    'Requests waiting',
    'Booking requests whose hold has not ended, waiting for the center.',
  ),
  bookingsConfirmed(
    'bookings_confirmed',
    'Bookings confirmed',
    'Confirmed by a center (all periods).',
  ),
  bookingsRejected(
    'bookings_rejected',
    'Bookings rejected',
    'Refused by a center, with a reason.',
  ),
  bookingsCanceled(
    'bookings_canceled',
    'Bookings canceled',
    'Canceled by a student, a center or an administrator.',
  ),
  bookingsExpired(
    'bookings_expired',
    'Requests expired',
    'Holds that ended without a decision.',
  ),
  seatsQuota(
    'seats_quota',
    'Thanawia seats',
    'Seats centers gave Thanawia in listed periods that have not ended.',
  ),
  seatsConfirmed(
    'seats_confirmed',
    'Seats taken',
    'Confirmed bookings in those periods.',
  ),
  seatsHeld(
    'seats_held',
    'Seats held',
    'Requests waiting in those periods (a hold keeps the seat).',
  ),
  seatsAvailable(
    'seats_available',
    'Seats available',
    'Seats left in periods whose quota is confirmed.',
  ),
  centersToVerify(
    'centers_to_verify',
    'Centers to verify',
    'Waiting for an administrator\'s verification.',
  ),
  teachersToVerify(
    'teachers_to_verify',
    'Teachers to verify',
    'Waiting for an administrator\'s verification.',
  ),
  invitationsPending(
    'invitations_pending',
    'Invitations open',
    'Owner, teacher, administrator and staff codes not yet used.',
  ),
  accountsSuspended(
    'accounts_suspended',
    'Accounts suspended',
    'Banned from signing in by an administrator.',
  );

  const Metric(this.key, this.label, this.definition);

  final String key;
  final String label;
  final String definition;
}

final class Overview with ValueEquality {
  const Overview({
    required this.metrics,
    required this.attention,
    required this.recent,
  });

  final Metrics metrics;
  final Queues attention;
  final List<AuditEntry> recent;

  @override
  List<Object?> get props => [metrics, attention, recent];
}

/// What waits for an administrator (admin_queues).
final class Queues with ValueEquality {
  const Queues({
    required this.centersToVerify,
    required this.teachersToVerify,
    required this.invitationsExpiring,
    required this.requestsWaiting,
    required this.securityEvents,
  });

  final List<ReviewItem> centersToVerify;
  final List<ReviewItem> teachersToVerify;
  final List<ExpiringInvitation> invitationsExpiring;
  final List<WaitingRequests> requestsWaiting;
  final List<AuditEntry> securityEvents;

  int get reviewCount => centersToVerify.length + teachersToVerify.length;

  @override
  List<Object?> get props => [
    centersToVerify,
    teachersToVerify,
    invitationsExpiring,
    requestsWaiting,
    securityEvents,
  ];
}

final class ReviewItem with ValueEquality {
  const ReviewItem({
    required this.id,
    required this.name,
    required this.status,
    required this.isDemo,
    required this.since,
  });

  final String id;
  final String name;
  final String status;
  final bool isDemo;
  final DateTime since;

  @override
  List<Object?> get props => [id, name, status, isDemo, since];
}

final class ExpiringInvitation with ValueEquality {
  const ExpiringInvitation({
    required this.id,
    required this.kind,
    required this.email,
    required this.expiresAt,
    required this.target,
  });

  final String id;
  final String kind;
  final String email;
  final DateTime expiresAt;
  final String? target;

  @override
  List<Object?> get props => [id, kind, email, expiresAt, target];
}

/// A center with booking requests waiting more than a day.
final class WaitingRequests with ValueEquality {
  const WaitingRequests({
    required this.centerId,
    required this.centerName,
    required this.waiting,
    required this.oldest,
  });

  final String centerId;
  final String centerName;
  final int waiting;
  final DateTime oldest;

  @override
  List<Object?> get props => [centerId, centerName, waiting, oldest];
}

/// One audit log entry (no passwords, tokens or codes are ever recorded).
final class AuditEntry with ValueEquality {
  const AuditEntry({
    required this.at,
    required this.action,
    required this.entity,
    this.id,
    this.actor,
    this.entityId,
    this.centerName,
    this.reason,
    this.outcome,
    this.details,
  });

  final int? id;
  final DateTime at;

  /// The actor's email; null for the system or a deleted account.
  final String? actor;
  final String action;
  final String entity;
  final String? entityId;
  final String? centerName;
  final String? reason;
  final String? outcome;

  /// The recorded details as short "key: value" text.
  final String? details;

  @override
  List<Object?> get props => [
    id,
    at,
    actor,
    action,
    entity,
    entityId,
    centerName,
    reason,
    outcome,
    details,
  ];
}

final class SystemStatus with ValueEquality {
  const SystemStatus({
    required this.databaseTime,
    required this.rulesTime,
    required this.latestMigration,
    required this.migrationsRecorded,
    required this.tablesWithoutRls,
    required this.realtimeTables,
    required this.lastAuditEntry,
    required this.holdsLive,
  });

  final DateTime databaseTime;

  /// The clock the booking rules use (app_now); equal to the database time
  /// unless a test clock is set.
  final DateTime rulesTime;
  final String? latestMigration;
  final int? migrationsRecorded;
  final int tablesWithoutRls;
  final List<String> realtimeTables;
  final DateTime? lastAuditEntry;
  final int holdsLive;

  @override
  List<Object?> get props => [
    databaseTime,
    rulesTime,
    latestMigration,
    migrationsRecorded,
    tablesWithoutRls,
    realtimeTables,
    lastAuditEntry,
    holdsLive,
  ];
}

final class StudentRow with ValueEquality {
  const StudentRow({
    required this.id,
    required this.name,
    required this.grade,
    required this.area,
    required this.system,
    required this.joined,
    required this.lastSignIn,
    required this.suspended,
    required this.registrations,
    required this.activeBookings,
  });

  final String id;
  final String name;
  final String grade;
  final String area;
  final String system;
  final DateTime joined;
  final DateTime? lastSignIn;
  final bool suspended;
  final int registrations;
  final int activeBookings;

  @override
  List<Object?> get props => [id, name, suspended, activeBookings];
}

final class StudentDetail with ValueEquality {
  const StudentDetail({
    required this.id,
    required this.name,
    required this.email,
    required this.grade,
    required this.area,
    required this.system,
    required this.track,
    required this.joined,
    required this.lastSignIn,
    required this.roles,
    required this.suspendedAt,
    required this.suspensionReason,
    required this.registrations,
    required this.bookings,
  });

  final String id;
  final String name;
  final String? email;
  final String grade;
  final String area;
  final String system;
  final String? track;
  final DateTime joined;
  final DateTime? lastSignIn;
  final List<String> roles;
  final DateTime? suspendedAt;
  final String? suspensionReason;
  final List<StudentRegistration> registrations;
  final List<StudentBooking> bookings;

  bool get suspended => suspendedAt != null;

  @override
  List<Object?> get props => [id, suspendedAt, registrations, bookings];
}

final class StudentRegistration with ValueEquality {
  const StudentRegistration({
    required this.id,
    required this.center,
    required this.year,
    required this.status,
    required this.submittedAt,
    required this.decidedAt,
  });

  final String id;
  final String center;
  final String year;
  final String status;
  final DateTime? submittedAt;
  final DateTime? decidedAt;

  @override
  List<Object?> get props => [id, status];
}

final class StudentBooking with ValueEquality {
  const StudentBooking({
    required this.id,
    required this.classTitle,
    required this.center,
    required this.period,
    required this.status,
    required this.requestedAt,
    required this.decidedAt,
  });

  final String id;
  final String classTitle;
  final String? center;
  final String period;
  final String status;
  final DateTime requestedAt;
  final DateTime? decidedAt;

  @override
  List<Object?> get props => [id, status];
}

final class CenterRow with ValueEquality {
  const CenterRow({
    required this.id,
    required this.name,
    required this.status,
    required this.verification,
    required this.suspended,
    required this.isDemo,
    required this.branches,
    required this.classesListed,
    required this.owners,
    required this.staff,
    required this.enrollments,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String status;
  final String verification;
  final bool suspended;
  final bool isDemo;
  final int branches;
  final int classesListed;
  final int owners;
  final int staff;
  final int enrollments;
  final DateTime createdAt;

  @override
  List<Object?> get props => [id, name, status, verification, suspended];
}

/// What a change of a center's status would touch, shown before it is made.
final class CenterImpact with ValueEquality {
  const CenterImpact({
    required this.classesListed,
    required this.requestsWaiting,
    required this.bookingsConfirmed,
    required this.registrationsActive,
    required this.lecturesNext30Days,
    required this.members,
  });

  final int classesListed;
  final int requestsWaiting;
  final int bookingsConfirmed;
  final int registrationsActive;
  final int lecturesNext30Days;
  final int members;

  @override
  List<Object?> get props => [
    classesListed,
    requestsWaiting,
    bookingsConfirmed,
    registrationsActive,
    lecturesNext30Days,
    members,
  ];
}

final class BranchBrief with ValueEquality {
  const BranchBrief({
    required this.id,
    required this.name,
    required this.area,
    required this.address,
    required this.status,
  });

  final String id;
  final String name;
  final String area;
  final String? address;
  final String status;

  @override
  List<Object?> get props => [id, name, status];
}

final class Member with ValueEquality {
  const Member({
    required this.grantId,
    required this.email,
    required this.role,
    required this.since,
  });

  final String grantId;
  final String email;
  final String role;
  final DateTime since;

  @override
  List<Object?> get props => [grantId, role];
}

/// A teacher-to-center assignment, seen from either side.
final class Affiliation with ValueEquality {
  const Affiliation({
    required this.id,
    required this.name,
    required this.status,
    required this.since,
    required this.decidedAt,
  });

  /// The teacher's id (on a center) or the center's id (on a teacher).
  final String id;
  final String name;
  final String status;
  final DateTime since;
  final DateTime? decidedAt;

  @override
  List<Object?> get props => [id, status];
}

final class ClassBrief with ValueEquality {
  const ClassBrief({
    required this.id,
    required this.title,
    required this.place,
    required this.status,
    required this.confirmed,
    required this.waiting,
  });

  final String id;
  final String title;

  /// The branch (on a center) or the center (on a teacher).
  final String? place;
  final String status;
  final int confirmed;
  final int waiting;

  @override
  List<Object?> get props => [id, status, confirmed, waiting];
}

final class Contact with ValueEquality {
  const Contact({
    required this.id,
    required this.kind,
    required this.phone,
    required this.verifiedOn,
  });

  final String id;
  final String kind;
  final String phone;
  final CalendarDate? verifiedOn;

  @override
  List<Object?> get props => [id, kind, phone];
}

final class InvitationBrief with ValueEquality {
  const InvitationBrief({
    required this.id,
    required this.email,
    required this.status,
    required this.expiresAt,
  });

  final String id;
  final String email;
  final String status;
  final DateTime expiresAt;

  @override
  List<Object?> get props => [id, status];
}

final class CenterDetail with ValueEquality {
  const CenterDetail({
    required this.id,
    required this.name,
    required this.description,
    required this.coverPath,
    required this.status,
    required this.verification,
    required this.verificationNote,
    required this.verifiedAt,
    required this.suspendedAt,
    required this.suspensionReason,
    required this.isDemo,
    required this.createdAt,
    required this.branches,
    required this.members,
    required this.teachers,
    required this.classes,
    required this.contacts,
    required this.invitations,
    required this.impact,
  });

  final String id;
  final String name;
  final String? description;
  final String? coverPath;
  final String status;
  final String verification;
  final String? verificationNote;
  final DateTime? verifiedAt;
  final DateTime? suspendedAt;
  final String? suspensionReason;
  final bool isDemo;
  final DateTime createdAt;
  final List<BranchBrief> branches;
  final List<Member> members;
  final List<Affiliation> teachers;
  final List<ClassBrief> classes;
  final List<Contact> contacts;
  final List<InvitationBrief> invitations;
  final CenterImpact impact;

  bool get suspended => suspendedAt != null;

  @override
  List<Object?> get props => [
    id,
    name,
    description,
    coverPath,
    status,
    verification,
    suspendedAt,
    members,
    teachers,
    classes,
    contacts,
    invitations,
    impact,
  ];
}

final class BranchRow with ValueEquality {
  const BranchRow({
    required this.id,
    required this.name,
    required this.centerId,
    required this.centerName,
    required this.area,
    required this.address,
    required this.status,
    required this.isDemo,
    required this.classesListed,
    required this.verifiedOn,
  });

  final String id;
  final String name;
  final String centerId;
  final String centerName;
  final String area;
  final String? address;
  final String status;
  final bool isDemo;
  final int classesListed;
  final CalendarDate? verifiedOn;

  @override
  List<Object?> get props => [id, name, status];
}

final class TeacherRow with ValueEquality {
  const TeacherRow({
    required this.id,
    required this.name,
    required this.subject,
    required this.status,
    required this.verification,
    required this.suspended,
    required this.isDemo,
    required this.linked,
    required this.centers,
    required this.classesListed,
    required this.enrollments,
    required this.createdAt,
    this.archived = false,
  });

  final String id;
  final String name;
  final String subject;
  final String status;
  final String verification;
  final bool archived;
  final bool suspended;
  final bool isDemo;
  final bool linked;
  final int centers;
  final int classesListed;
  final int enrollments;
  final DateTime createdAt;

  @override
  List<Object?> get props => [
    id,
    name,
    status,
    verification,
    suspended,
    archived,
  ];
}

/// The account a teacher record is linked to.
final class AccountLink with ValueEquality {
  const AccountLink({
    required this.grantId,
    required this.email,
    required this.since,
  });

  final String grantId;
  final String email;
  final DateTime since;

  @override
  List<Object?> get props => [grantId, email];
}

final class TeacherDetail with ValueEquality {
  const TeacherDetail({
    required this.id,
    required this.name,
    required this.subjectId,
    required this.subject,
    required this.about,
    required this.photoPath,
    required this.status,
    required this.verification,
    required this.verificationNote,
    required this.verifiedAt,
    required this.suspendedAt,
    required this.suspensionReason,
    required this.isDemo,
    required this.createdAt,
    required this.account,
    required this.centers,
    required this.classes,
    required this.contacts,
    required this.invitations,
  });

  final String id;
  final String name;
  final String subjectId;
  final String subject;
  final String? about;
  final String? photoPath;
  final String status;
  final String verification;
  final String? verificationNote;
  final DateTime? verifiedAt;
  final DateTime? suspendedAt;
  final String? suspensionReason;
  final bool isDemo;
  final DateTime createdAt;
  final AccountLink? account;
  final List<Affiliation> centers;
  final List<ClassBrief> classes;
  final List<Contact> contacts;
  final List<InvitationBrief> invitations;

  bool get suspended => suspendedAt != null;

  @override
  List<Object?> get props => [
    id,
    name,
    subjectId,
    about,
    photoPath,
    status,
    verification,
    suspendedAt,
    account,
    centers,
    classes,
    contacts,
    invitations,
  ];
}

final class InvitationRow with ValueEquality {
  const InvitationRow({
    required this.id,
    required this.role,
    required this.email,
    required this.target,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
    required this.decidedAt,
    required this.invitedBy,
    required this.revocable,
  });

  final String id;
  final String role;
  final String email;
  final String? target;
  final String status;
  final DateTime createdAt;
  final DateTime expiresAt;
  final DateTime? decidedAt;
  final String? invitedBy;

  /// A pending role invitation (staff invitations are the centers' own).
  final bool revocable;

  @override
  List<Object?> get props => [id, status];
}

/// A new invitation: the code is shown once and never stored here.
final class NewInvitation with ValueEquality {
  const NewInvitation({
    required this.id,
    required this.code,
    required this.expiresAt,
  });

  final String id;
  final String code;
  final DateTime expiresAt;

  @override
  List<Object?> get props => [id, code, expiresAt];
}

final class PeriodSeats with ValueEquality {
  const PeriodSeats({
    required this.label,
    required this.startsOn,
    required this.endsOn,
    required this.quota,
    required this.confirmed,
    required this.held,
    required this.seatsLeft,
  });

  final String label;
  final CalendarDate startsOn;
  final CalendarDate endsOn;
  final int quota;
  final int confirmed;
  final int held;

  /// Null when the quota is not confirmed (no count is shown then).
  final int? seatsLeft;

  @override
  List<Object?> get props => [label, quota, confirmed, held, seatsLeft];
}

final class ClassRow with ValueEquality {
  const ClassRow({
    required this.id,
    required this.title,
    required this.centerId,
    required this.centerName,
    required this.branch,
    required this.status,
    required this.bookingsEnabled,
    required this.isDemo,
    required this.periods,
    this.subjectId,
    this.gradeIds = const [],
    this.gradeNames = const [],
    this.classification,
    this.classificationText,
    this.suggestions = const [],
  });

  final String id;
  final String title;
  final String? centerId;
  final String? centerName;
  final String? branch;
  final String status;
  final bool bookingsEnabled;
  final bool isDemo;
  final List<PeriodSeats> periods;
  final String? subjectId;
  final List<String> gradeIds;
  final List<String> gradeNames;

  /// Null while the class is not classified (a legacy class, migration 21).
  final ClassClassification? classification;

  /// The classification in words, as the server names it.
  final String? classificationText;

  /// Hints for an unclassified class (never applied by themselves).
  final List<ClassificationHint> suggestions;

  bool get classified => classification != null;

  @override
  List<Object?> get props => [
    id,
    status,
    bookingsEnabled,
    periods,
    classificationText,
  ];
}

/// For one education system: whether the class's grades need a track there,
/// and the tracks that fit its subject.
final class ClassificationHint with ValueEquality {
  const ClassificationHint({
    required this.systemId,
    required this.system,
    required this.needsTracks,
    required this.tracks,
  });

  final String systemId;
  final String system;
  final bool needsTracks;
  final List<String> tracks;

  @override
  List<Object?> get props => [systemId, needsTracks, tracks];
}

final class RegistrationRow with ValueEquality {
  const RegistrationRow({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.centerId,
    required this.centerName,
    required this.year,
    required this.status,
    required this.version,
    required this.submittedAt,
    required this.decidedAt,
  });

  final String id;
  final String studentId;
  final String studentName;
  final String centerId;
  final String centerName;
  final String year;
  final String status;
  final int version;
  final DateTime? submittedAt;
  final DateTime? decidedAt;

  @override
  List<Object?> get props => [id, status, version];
}

final class BookingRow with ValueEquality {
  const BookingRow({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.classTitle,
    required this.centerId,
    required this.centerName,
    required this.period,
    required this.status,
    required this.requestedAt,
    required this.decidedAt,
    required this.holdEndsAt,
    required this.paymentStatus,
    required this.endedBy,
  });

  final String id;
  final String studentId;
  final String studentName;
  final String classTitle;
  final String? centerId;
  final String? centerName;
  final String period;

  /// pending (a hold that has not ended), confirmed, rejected, canceled or
  /// expired, as the server reads it now.
  final String status;
  final DateTime requestedAt;
  final DateTime? decidedAt;
  final DateTime? holdEndsAt;
  final String? paymentStatus;
  final String? endedBy;

  @override
  List<Object?> get props => [id, status];
}

final class BookingDetail with ValueEquality {
  const BookingDetail({
    required this.id,
    required this.studentName,
    required this.studentId,
    required this.classTitle,
    required this.centerName,
    required this.branch,
    required this.period,
    required this.periodStarts,
    required this.periodEnds,
    required this.status,
    required this.requestedAt,
    required this.holdEndsAt,
    required this.decidedAt,
    required this.decidedBy,
    required this.reason,
    required this.endedBy,
    required this.paymentStatus,
    required this.seatsLeft,
    required this.quota,
    required this.history,
  });

  final String id;
  final String studentName;
  final String studentId;
  final String classTitle;
  final String? centerName;
  final String? branch;
  final String period;
  final CalendarDate periodStarts;
  final CalendarDate periodEnds;
  final String status;
  final DateTime requestedAt;
  final DateTime? holdEndsAt;
  final DateTime? decidedAt;
  final String? decidedBy;
  final String? reason;
  final String? endedBy;
  final String? paymentStatus;
  final int? seatsLeft;
  final int? quota;
  final List<AuditEntry> history;

  bool get cancelable => status == 'pending' || status == 'confirmed';

  @override
  List<Object?> get props => [id, status, decidedAt, history];
}

/// The kinds of catalog items an administrator manages.
enum CatalogKind {
  area('area', 'Areas'),
  system('system', 'Education systems'),
  grade('grade', 'Grades'),
  track('track', 'Tracks'),
  trackOption('track_option', 'Track options'),
  subject('subject', 'Subjects'),
  trackSubject('track_subject', 'Track subjects'),
  year('year', 'Academic years');

  const CatalogKind(this.key, this.label);

  final String key;
  final String label;

  /// Links between items (created from two or three existing items).
  bool get isLink => this == trackOption || this == trackSubject;
}

final class CatalogEntry with ValueEquality {
  const CatalogEntry({
    required this.kind,
    required this.id,
    required this.name,
    required this.active,
    this.used,
    this.detail,
    this.nameAr,
    this.hasArabicName = false,
    this.parentId,
    this.iconKey,
    this.hasIcon = false,
  });

  final CatalogKind kind;

  /// The Arabic name, when one was entered.
  final String? nameAr;

  /// Whether the server keeps an Arabic name for this item (migration 40).
  final bool hasArabicName;

  /// For a track: the education system it belongs to.
  final String? parentId;

  /// For a subject: which icon the apps draw, when one was chosen.
  final String? iconKey;

  /// Whether the server returns and saves a subject's icon (migration 42).
  final bool hasIcon;

  /// The item's id, or "a|b" / "a|b|c" for a link.
  final String id;
  final String name;
  final bool active;

  /// How many records use it (profiles, branches, classes...), when known.
  final int? used;
  final String? detail;

  @override
  List<Object?> get props => [
    kind,
    id,
    name,
    active,
    used,
    detail,
    nameAr,
    hasArabicName,
    parentId,
    iconKey,
    hasIcon,
  ];
}

final class Catalog with ValueEquality {
  const Catalog(this.entries);

  final Map<CatalogKind, List<CatalogEntry>> entries;

  List<CatalogEntry> of(CatalogKind kind) => entries[kind] ?? const [];

  /// Whether new items of [kind] can be given an Arabic name.
  bool takesArabicName(CatalogKind kind) =>
      of(kind).any((e) => e.hasArabicName);

  /// Whether a new subject can be given an icon.
  bool takesIcon(CatalogKind kind) => of(kind).any((e) => e.hasIcon);

  /// Whether [trackId] has a subject list. A track without one takes every
  /// subject; a track with one takes only the listed ones.
  bool hasSubjectList(String trackId) => of(
    CatalogKind.trackSubject,
  ).any((link) => link.active && link.id.split('|').first == trackId);

  /// The subjects on at least one track's list.
  Set<String> get listedSubjects => {
    for (final link in of(CatalogKind.trackSubject))
      if (link.active) link.id.split('|').last,
  };

  /// Active items of a kind, as choices.
  List<CatalogEntry> choices(CatalogKind kind) => [
    for (final e in of(kind))
      if (e.active) e,
  ];

  @override
  List<Object?> get props => [for (final k in CatalogKind.values) of(k)];
}

final class GrantRow with ValueEquality {
  const GrantRow({
    required this.id,
    required this.accountId,
    required this.email,
    required this.role,
    required this.adminLevel,
    required this.centerName,
    required this.teacherName,
    required this.status,
    required this.createdAt,
    required this.revokedAt,
    required this.grantedBy,
    required this.suspended,
    required this.isMe,
  });

  final String id;
  final String accountId;
  final String email;
  final String role;
  final String? adminLevel;
  final String? centerName;
  final String? teacherName;
  final String status;
  final DateTime createdAt;
  final DateTime? revokedAt;
  final String? grantedBy;
  final bool suspended;
  final bool isMe;

  @override
  List<Object?> get props => [id, status, adminLevel, suspended];
}

/// Booking requests made in the range and what became of them.
final class RequestFigures with ValueEquality {
  const RequestFigures({
    required this.requests,
    required this.confirmed,
    required this.rejected,
    required this.canceled,
    required this.expired,
    required this.waiting,
    required this.uniqueStudents,
  });

  final int requests;
  final int confirmed;
  final int rejected;
  final int canceled;
  final int expired;
  final int waiting;
  final int uniqueStudents;

  /// confirmed / (confirmed + rejected); null when no request was decided.
  double? get approvalRate {
    final decided = confirmed + rejected;
    return decided == 0 ? null : confirmed / decided;
  }

  /// canceled / requests; null when there was no request.
  double? get cancellationRate => requests == 0 ? null : canceled / requests;

  @override
  List<Object?> get props => [
    requests,
    confirmed,
    rejected,
    canceled,
    expired,
    waiting,
    uniqueStudents,
  ];
}

final class Breakdown with ValueEquality {
  const Breakdown(this.name, this.enrollments, this.students);

  final String name;
  final int enrollments;
  final int students;

  @override
  List<Object?> get props => [name, enrollments, students];
}

/// Active enrollments: confirmed bookings of periods that have not ended.
final class Enrollments with ValueEquality {
  const Enrollments({
    required this.enrollments,
    required this.uniqueStudents,
    required this.byCenter,
    required this.byTeacher,
    required this.bySubject,
    required this.byArea,
  });

  final int enrollments;
  final int uniqueStudents;
  final List<Breakdown> byCenter;
  final List<Breakdown> byTeacher;
  final List<Breakdown> bySubject;
  final List<Breakdown> byArea;

  @override
  List<Object?> get props => [
    enrollments,
    uniqueStudents,
    byCenter,
    byTeacher,
    bySubject,
    byArea,
  ];
}

final class GrowthWeek with ValueEquality {
  const GrowthWeek({
    required this.weekStart,
    required this.students,
    required this.teachers,
    required this.centers,
    required this.registrations,
    required this.bookings,
  });

  final CalendarDate weekStart;
  final int students;
  final int teachers;
  final int centers;
  final int registrations;
  final int bookings;

  @override
  List<Object?> get props => [
    weekStart,
    students,
    teachers,
    centers,
    registrations,
    bookings,
  ];
}

final class OccupancyRow with ValueEquality {
  const OccupancyRow({
    required this.title,
    required this.center,
    required this.period,
    required this.quota,
    required this.confirmed,
    required this.held,
    required this.seatsLeft,
  });

  final String title;
  final String? center;
  final String period;
  final int quota;
  final int confirmed;
  final int held;
  final int? seatsLeft;

  @override
  List<Object?> get props => [title, period, quota, confirmed, held];
}

final class AdminReport with ValueEquality {
  const AdminReport({
    required this.from,
    required this.to,
    required this.requests,
    required this.active,
    required this.weeks,
    required this.occupancy,
  });

  final CalendarDate from;
  final CalendarDate to;
  final RequestFigures requests;
  final Enrollments active;
  final List<GrowthWeek> weeks;
  final List<OccupancyRow> occupancy;

  @override
  List<Object?> get props => [from, to, requests, active, weeks, occupancy];
}
