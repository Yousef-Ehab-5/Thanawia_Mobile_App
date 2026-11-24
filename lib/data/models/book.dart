import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/models/ids.dart';

/// Identifies a [Book].
extension type const BookId(String value) implements Object {}

/// Whether a book can be had (shown as information; there is no cart).
enum BookAvailability { inStock, limited, outOfStock }

/// A study book in the catalog (PRD book discovery). Demo books are fictional.
final class Book with ValueEquality {
  const Book({
    required this.id,
    required this.title,
    required this.subjectId,
    required this.gradeId,
    required this.price,
    required this.availability,
    required this.seller,
    required this.description,
    this.publisher,
    this.isDemo = true,
  });

  final BookId id;
  final String title;
  final SubjectId subjectId;
  final GradeId gradeId;
  final Money price;
  final BookAvailability availability;

  /// Who sells it (a bookshop or center library).
  final String seller;
  final String description;
  final String? publisher;
  final bool isDemo;

  @override
  List<Object?> get props => [
    id,
    title,
    subjectId,
    gradeId,
    price,
    availability,
    seller,
    description,
    publisher,
    isDemo,
  ];
}
