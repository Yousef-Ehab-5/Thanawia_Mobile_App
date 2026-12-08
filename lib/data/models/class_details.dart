import 'package:thanawia/data/models/ids.dart';

/// Who runs a class. It is separate from how the class is taught: a center
/// class or a private group may also be online or hybrid.
enum ClassHosting { center, privateGroup, online }

/// How a class is taught.
enum DeliveryMode { inPerson, online, hybrid }

/// The facts of a class beyond its subject, grades, times and price
/// (migration 46). A class made before them has none and is shown as before.
/// The venue address, the join link and the payment instructions are **not**
/// here: only a confirmed student receives them.
final class ClassDetails {
  const ClassDetails({
    required this.hosting,
    required this.delivery,
    this.title,
    this.description,
    this.groupName,
    this.areaId,
    this.onlinePlatform,
  });

  final ClassHosting hosting;
  final DeliveryMode delivery;
  final String? title;
  final String? description;

  /// The private group's name.
  final String? groupName;

  /// The area a private group meets in.
  final AreaId? areaId;
  final String? onlinePlatform;

  @override
  bool operator ==(Object other) =>
      other is ClassDetails &&
      other.hosting == hosting &&
      other.delivery == delivery &&
      other.title == title &&
      other.description == description &&
      other.groupName == groupName &&
      other.areaId == areaId &&
      other.onlinePlatform == onlinePlatform;

  @override
  int get hashCode => Object.hash(
    hosting,
    delivery,
    title,
    description,
    groupName,
    areaId,
    onlinePlatform,
  );
}
