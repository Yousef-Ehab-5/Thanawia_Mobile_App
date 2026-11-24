import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/books/books_repository.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/models/book.dart';

/// Fictional demo books (clearly labelled "Demo" in the UI). The titles, prices
/// and sellers are invented for the prototype.
final class DemoBooksRepository implements BooksRepository {
  const DemoBooksRepository();

  static final List<Book> _books = [
    Book(
      id: const BookId('demo-book-physics-1'),
      title: 'Physics Made Clear: Mechanics',
      subjectId: DemoIds.physics,
      gradeId: DemoIds.secondary3,
      price: Money.pounds(180),
      availability: BookAvailability.inStock,
      seller: 'Demo Bookshop, Shoubra',
      publisher: 'Demo Press',
      description:
          'Worked examples and practice problems for the mechanics unit, '
          'with step-by-step solutions.',
    ),
    Book(
      id: const BookId('demo-book-physics-2'),
      title: 'Physics Revision Workbook',
      subjectId: DemoIds.physics,
      gradeId: DemoIds.secondary2,
      price: Money.pounds(120),
      availability: BookAvailability.limited,
      seller: 'Demo Bookshop, Shoubra',
      publisher: 'Demo Press',
      description: 'A short workbook for end-of-term revision.',
    ),
    Book(
      id: const BookId('demo-book-chem-1'),
      title: 'Organic Chemistry Essentials',
      subjectId: DemoIds.chemistry,
      gradeId: DemoIds.secondary3,
      price: Money.pounds(200),
      availability: BookAvailability.inStock,
      seller: 'Demo Library, Ain Shams',
      publisher: 'Demo Press',
      description: 'Reaction maps and mechanisms explained with diagrams.',
    ),
    Book(
      id: const BookId('demo-book-math-1'),
      title: 'Calculus Practice Pack',
      subjectId: DemoIds.math,
      gradeId: DemoIds.secondary3,
      price: Money.pounds(160),
      availability: BookAvailability.inStock,
      seller: 'Demo Bookshop, Shoubra',
      publisher: 'Demo Academic',
      description: 'Graded problem sets from basic to exam level.',
    ),
    Book(
      id: const BookId('demo-book-math-2'),
      title: 'Algebra Foundations',
      subjectId: DemoIds.math,
      gradeId: DemoIds.secondary1,
      price: Money.pounds(110),
      availability: BookAvailability.outOfStock,
      seller: 'Demo Library, Ain Shams',
      publisher: 'Demo Academic',
      description: 'A gentle start to secondary-school algebra.',
    ),
    Book(
      id: const BookId('demo-book-english-1'),
      title: 'English Grammar in Use',
      subjectId: DemoIds.english,
      gradeId: DemoIds.secondary1,
      price: Money.pounds(95),
      availability: BookAvailability.inStock,
      seller: 'Demo Bookshop, Shoubra',
      description: 'Rules, examples and exercises for everyday grammar.',
    ),
    Book(
      id: const BookId('demo-book-english-2'),
      title: 'Essay Writing for Exams',
      subjectId: DemoIds.english,
      gradeId: DemoIds.secondary3,
      price: Money.pounds(130),
      availability: BookAvailability.limited,
      seller: 'Demo Library, Ain Shams',
      description: 'Structures and model answers for exam essays.',
    ),
    Book(
      id: const BookId('demo-book-bio-1'),
      title: 'Biology Diagrams Atlas',
      subjectId: DemoIds.biology,
      gradeId: DemoIds.secondary2,
      price: Money.pounds(140),
      availability: BookAvailability.inStock,
      seller: 'Demo Bookshop, Shoubra',
      description: 'Labelled diagrams for every body system.',
    ),
    Book(
      id: const BookId('demo-book-arabic-1'),
      title: 'Arabic Grammar Simplified',
      subjectId: DemoIds.arabic,
      gradeId: DemoIds.secondary2,
      price: Money.pounds(85),
      availability: BookAvailability.inStock,
      seller: 'Demo Library, Ain Shams',
      description: 'Clear rules with plenty of exercises.',
    ),
  ];

  @override
  Future<Result<List<Book>>> books() async => Ok(_books);

  @override
  Future<Result<Book>> book(BookId id) async {
    for (final b in _books) {
      if (b.id == id) return Ok(b);
    }
    return const Err(NotFoundFailure());
  }
}
