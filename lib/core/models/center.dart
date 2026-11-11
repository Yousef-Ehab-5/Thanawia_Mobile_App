import 'verification_status.dart';

/// An educational center. A center has one or more branches; it never has a
/// single address of its own.
class Center {
  const Center({
    required this.id,
    required this.name,
    required this.description,
    required this.contactPhone,
    required this.lastUpdated,
    this.verificationStatus = VerificationStatus.unverified,
  });

  final String id;
  final String name;
  final String description;
  final String contactPhone;
  final DateTime lastUpdated;
  final VerificationStatus verificationStatus;

  Center copyWith({
    String? name,
    String? description,
    String? contactPhone,
    DateTime? lastUpdated,
    VerificationStatus? verificationStatus,
  }) {
    return Center(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      contactPhone: contactPhone ?? this.contactPhone,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      verificationStatus: verificationStatus ?? this.verificationStatus,
    );
  }

  @override
  bool operator ==(Object other) => other is Center && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Center($id, $name)';
}
