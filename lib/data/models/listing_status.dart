/// Whether a teacher, center, branch or offering is visible to students.
///
/// Repositories return only published records to screens (PRD §9, CLAUDE.md
/// security model). An unlisted record behaves as "no longer listed".
enum ListingStatus { published, unlisted }
