import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/models/book.dart';

/// The book catalog (read-only). Book **discovery** only: no cart, checkout or
/// orders (those stay blocked until fulfillment is decided, D1).
abstract interface class BooksRepository {
  Future<Result<List<Book>>> books();

  Future<Result<Book>> book(BookId id);
}

/// The books repository. Throws until overridden (ADR-001).
final booksRepositoryProvider = Provider<BooksRepository>(
  (ref) => throw UnimplementedError(
    'booksRepositoryProvider must be overridden in bootstrap.dart or in the '
    'test.',
  ),
);
