// Typed identifiers. Each wraps a String at zero runtime cost, so a teacher ID
// can't be passed where a branch ID is expected. IDs are opaque: screens never
// parse them, and the backend (Phase 7) may use UUIDs.

/// Identifies a [Subject].
extension type const SubjectId(String value) implements Object {}

/// Identifies a [Grade].
extension type const GradeId(String value) implements Object {}

/// Identifies an [Area].
extension type const AreaId(String value) implements Object {}

/// Identifies a [Teacher].
extension type const TeacherId(String value) implements Object {}

/// Identifies an [EducationCenter].
extension type const CenterId(String value) implements Object {}

/// Identifies a [Branch].
extension type const BranchId(String value) implements Object {}

/// Identifies an [Offering].
extension type const OfferingId(String value) implements Object {}

/// Identifies an [EducationSystem] (Thanaweya Amma or the Egyptian
/// Baccalaureate). Stored on the device, so the values are permanent.
extension type const EducationSystemId(String value) implements Object {}

/// Identifies an [AcademicTrack]. Prefixed by its system, so two tracks of
/// different systems can never share an ID. Stored on the device, so the values
/// are permanent.
extension type const AcademicTrackId(String value) implements Object {}

/// Identifies the student who owns registrations and bookings. In this phase an
/// account is a student account (parent-managed accounts are deferred), so the
/// ID is the account's. The demo uses one simulated student.
extension type const StudentId(String value) implements Object {}

/// Identifies an [AcademicYear] of a center's registration.
extension type const AcademicYearId(String value) implements Object {}

/// Identifies a [Registration].
extension type const RegistrationId(String value) implements Object {}

/// Identifies a [BookingPeriod] (a month or a course of one group).
extension type const PeriodId(String value) implements Object {}

/// Identifies a [Booking].
extension type const BookingId(String value) implements Object {}
