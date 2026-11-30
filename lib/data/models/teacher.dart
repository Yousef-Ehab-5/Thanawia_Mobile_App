import 'package:thanawia/core/collection_equality.dart';
import 'package:thanawia/data/models/contact_channel.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/listing_status.dart';
import 'package:thanawia/data/models/model_validation.dart';

/// A teacher listed in Thanawia.
///
/// Where, what, when and how much they teach is described by their offerings
/// (`Offering`): a teacher can teach at several branches of several centers and
/// online. Grades, locations, prices and "last verified" dates are derived from
/// those offerings, never stored on the teacher (ADR-001).
final class Teacher {
  Teacher({
    required this.id,
    required String name,
    required this.mainSubjectId,
    required this.isDemo,
    String? about,
    this.photoUrl,
    Iterable<ContactChannel> contactChannels = const [],
    this.status = ListingStatus.published,
    String? nameAr,
  }) : name = requireText(name, 'name'),
       nameAr = requireTextOrNull(nameAr, 'nameAr'),
       about = requireTextOrNull(about, 'about'),
       contactChannels = requireContactChannels(
         contactChannels,
         isDemo: isDemo,
       );

  final TeacherId id;

  /// Full name, e.g. "Omar Nabil".
  final String name;

  /// The name in Arabic, when Thanawia recorded it (search finds it too).
  final String? nameAr;

  /// The subject shown on cards and under the name on the profile.
  final SubjectId mainSubjectId;

  /// The teacher's description; `null` hides the About section.
  final String? about;

  /// Portrait (published only with permission, PRD §9); `null` shows the
  /// neutral placeholder. Demo records have none until authorized synthetic
  /// photos are supplied (decision D6).
  final String? photoUrl;

  /// The teacher's own verified channels. Empty when there are none; the
  /// teacher profile then falls back to the center only where authorized (T-6).
  final List<ContactChannel> contactChannels;

  /// Fictional demo listing (labelled "Demo", contact disabled, never in
  /// release builds).
  final bool isDemo;

  final ListingStatus status;

  bool get isPublished => status == ListingStatus.published;

  @override
  bool operator ==(Object other) =>
      other is Teacher &&
      other.id == id &&
      other.name == name &&
      other.nameAr == nameAr &&
      other.mainSubjectId == mainSubjectId &&
      other.about == about &&
      other.photoUrl == photoUrl &&
      listsEqual(other.contactChannels, contactChannels) &&
      other.isDemo == isDemo &&
      other.status == status;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    nameAr,
    mainSubjectId,
    about,
    photoUrl,
    Object.hashAll(contactChannels),
    isDemo,
    status,
  );

  @override
  String toString() => 'Teacher($id, $name)';
}
