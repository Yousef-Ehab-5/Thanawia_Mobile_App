import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/books/books_repository.dart';
import 'package:thanawia/data/models/book.dart';
import 'package:thanawia/data/models/ids.dart';

/// Readable names of the demo subjects and grades.
const Map<String, String> subjectNames = {
  'physics': 'Physics',
  'chemistry': 'Chemistry',
  'math': 'Math',
  'english': 'English',
  'arabic': 'Arabic',
  'biology': 'Biology',
};

const Map<String, String> gradeNames = {
  'secondary-1': 'Secondary 1',
  'secondary-2': 'Secondary 2',
  'secondary-3': 'Secondary 3',
};

String subjectLabel(SubjectId id) => subjectNames[id.value] ?? id.value;
String gradeLabel(GradeId id) => gradeNames[id.value] ?? id.value;

sealed class BooksState {
  const BooksState();
}

final class BooksLoading extends BooksState {
  const BooksLoading();
}

final class BooksFailed extends BooksState {
  const BooksFailed();
}

final class BooksLoaded extends BooksState {
  const BooksLoaded({required this.all, this.query = '', this.subject});

  final List<Book> all;
  final String query;
  final SubjectId? subject;

  /// The subjects that have books, in a stable order.
  List<SubjectId> get subjects {
    final seen = <SubjectId>[];
    for (final b in all) {
      if (!seen.contains(b.subjectId)) seen.add(b.subjectId);
    }
    return seen;
  }

  /// The books matching the search and the subject.
  List<Book> get shown {
    final q = query.trim().toLowerCase();
    return [
      for (final b in all)
        if ((subject == null || b.subjectId == subject) &&
            (q.isEmpty ||
                b.title.toLowerCase().contains(q) ||
                subjectLabel(b.subjectId).toLowerCase().contains(q)))
          b,
    ];
  }

  BooksLoaded copyWith({
    String? query,
    SubjectId? subject,
    bool clear = false,
  }) => BooksLoaded(
    all: all,
    query: query ?? this.query,
    subject: clear ? null : (subject ?? this.subject),
  );
}

final booksProvider = NotifierProvider.autoDispose<BooksNotifier, BooksState>(
  BooksNotifier.new,
);

/// The book catalog's ViewModel: search and a subject filter.
class BooksNotifier extends Notifier<BooksState> {
  @override
  BooksState build() {
    unawaited(_load());
    return const BooksLoading();
  }

  Future<void> retry() async {
    state = const BooksLoading();
    await _load();
  }

  Future<void> _load() async {
    final result = await ref.read(booksRepositoryProvider).books();
    if (!ref.mounted) return;
    state = switch (result) {
      Err() => const BooksFailed(),
      Ok(:final value) => BooksLoaded(all: value),
    };
  }

  void search(String query) {
    final s = state;
    if (s is BooksLoaded) state = s.copyWith(query: query);
  }

  void filter(SubjectId? subject) {
    final s = state;
    if (s is BooksLoaded) {
      state = subject == null
          ? s.copyWith(clear: true)
          : s.copyWith(subject: subject);
    }
  }
}

sealed class BookState {
  const BookState();
}

final class BookLoading extends BookState {
  const BookLoading();
}

final class BookFailed extends BookState {
  const BookFailed();
}

final class BookLoaded extends BookState {
  const BookLoaded(this.book);

  final Book book;
}

final bookProvider = NotifierProvider.autoDispose
    .family<BookNotifier, BookState, BookId>(BookNotifier.new);

class BookNotifier extends Notifier<BookState> {
  BookNotifier(this.id);

  final BookId id;

  @override
  BookState build() {
    unawaited(_load());
    return const BookLoading();
  }

  Future<void> _load() async {
    final result = await ref.read(booksRepositoryProvider).book(id);
    if (!ref.mounted) return;
    state = switch (result) {
      Err() => const BookFailed(),
      Ok(:final value) => BookLoaded(value),
    };
  }
}
