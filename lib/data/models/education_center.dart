import 'package:thanawia/core/collection_equality.dart';
import 'package:thanawia/data/models/contact_channel.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/listing_status.dart';
import 'package:thanawia/data/models/model_validation.dart';

/// An educational center. Classes take place at its branches (`Branch`); a
/// center-wide schedule never exists (PRD FR-1).
final class EducationCenter {
  EducationCenter({
    required this.id,
    required String name,
    required this.isDemo,
    String? description,
    this.coverUrl,
    this.logoUrl,
    Iterable<ContactChannel> contactChannels = const [],
    this.status = ListingStatus.published,
    String? nameAr,
  }) : name = requireText(name, 'name'),
       nameAr = requireTextOrNull(nameAr, 'nameAr'),
       description = requireTextOrNull(description, 'description'),
       contactChannels = requireContactChannels(
         contactChannels,
         isDemo: isDemo,
       );

  final CenterId id;

  /// e.g. "Horizon Learning Center".
  final String name;

  /// The name in Arabic, when known (search finds it too).
  final String? nameAr;

  /// `null` hides the description.
  final String? description;

  /// Cover photo; `null` shows the neutral placeholder.
  final String? coverUrl;

  /// The center's logo, shown whole (never cropped).
  final String? logoUrl;

  /// The center's main verified channels, offered only when a branch has none
  /// and clearly labelled with the center name (C-4).
  final List<ContactChannel> contactChannels;

  final bool isDemo;

  final ListingStatus status;

  bool get isPublished => status == ListingStatus.published;

  @override
  bool operator ==(Object other) =>
      other is EducationCenter &&
      other.id == id &&
      other.name == name &&
      other.nameAr == nameAr &&
      other.description == description &&
      other.coverUrl == coverUrl &&
      other.logoUrl == logoUrl &&
      listsEqual(other.contactChannels, contactChannels) &&
      other.isDemo == isDemo &&
      other.status == status;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    description,
    coverUrl,
    logoUrl,
    Object.hashAll(contactChannels),
    isDemo,
    status,
  );

  @override
  String toString() => 'EducationCenter($id, $name)';
}
