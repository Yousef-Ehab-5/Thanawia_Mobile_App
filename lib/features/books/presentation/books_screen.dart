import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/book.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_chips.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_page.dart';
import 'package:thanawia/design_system/widgets/app_search_field.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/features/books/presentation/books_notifier.dart';

AppBadgeTone _tone(BookAvailability a) => switch (a) {
  BookAvailability.inStock => AppBadgeTone.success,
  BookAvailability.limited => AppBadgeTone.warning,
  BookAvailability.outOfStock => AppBadgeTone.neutral,
};

String _availability(BookAvailability a) => switch (a) {
  BookAvailability.inStock => 'In stock',
  BookAvailability.limited => 'Limited stock',
  BookAvailability.outOfStock => 'Out of stock',
};

/// Study books (PRD book discovery, prototype): search, filter by subject, and
/// open a book. No cart or checkout: a book's page only shows who sells it.
class BooksScreen extends ConsumerWidget {
  const BooksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(booksProvider);
    final notifier = ref.read(booksProvider.notifier);
    final demo = ref.watch(demoDataActiveProvider);
    return AppPage(
      title: 'Study books',
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(RoutePaths.homePath);
        }
      },
      children: [
        // The app bar already says "Study books": no second title.
        Text(
          'Find the right book for your class',
          style: context.appText.bodyMedium.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        if (demo)
          const AppMessageBanner(
            message: 'Demo: these books, prices and sellers are fictional.',
          ),
        const SizedBox(height: AppSpacing.s12),
        switch (state) {
          BooksLoading() => const AppLoadingRegion(
            semanticLabel: 'Loading books',
            child: SizedBox(height: 200),
          ),
          BooksFailed() => AppStateView(
            icon: Icons.error_outline,
            title: 'We couldn\'t load the books',
            message: 'Check your connection and try again.',
            actionLabel: 'Try again',
            actionStyle: AppStateActionStyle.primary,
            onAction: () => unawaited(notifier.retry()),
          ),
          BooksLoaded() => _loaded(context, state, notifier),
        },
      ],
    );
  }

  Widget _loaded(
    BuildContext context,
    BooksLoaded state,
    BooksNotifier notifier,
  ) {
    final shown = state.shown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _BooksSearch(onChanged: notifier.search),
        const SizedBox(height: AppSpacing.s12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              AppChoiceChip(
                label: 'All',
                selected: state.subject == null,
                onTap: () => notifier.filter(null),
              ),
              for (final s in state.subjects) ...[
                const SizedBox(width: AppSpacing.s8),
                AppChoiceChip(
                  label: subjectLabel(s),
                  selected: state.subject == s,
                  onTap: () => notifier.filter(s),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        if (shown.isEmpty)
          const AppStateView(
            icon: Icons.search_off_outlined,
            title: 'No books found',
            message: 'Try another word or subject.',
          ),
        for (final b in shown) ...[
          AppCard(
            onTap: () =>
                unawaited(context.push(RoutePaths.bookPage(b.id.value))),
            semanticLabel:
                '${b.title}, ${subjectLabel(b.subjectId)}, ${gradeLabel(b.gradeId)}, '
                '${b.price}, ${_availability(b.availability)}',
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 56,
                  height: 72,
                  decoration: BoxDecoration(
                    color: context.appColors.primarySoft,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(
                    Icons.menu_book_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.title, style: context.appText.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        '${subjectLabel(b.subjectId)} · ${gradeLabel(b.gradeId)}',
                        style: context.appText.bodyMedium.copyWith(
                          color: context.appColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: AppSpacing.s8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('${b.price}', style: context.appText.price),
                          AppStatusBadge(
                            label: _availability(b.availability),
                            tone: _tone(b.availability),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
        ],
      ],
    );
  }
}

/// One book (prototype): details, availability and the seller. The contact
/// action is disabled for demo listings.
class BookScreen extends ConsumerWidget {
  const BookScreen({required this.bookId, super.key});

  final BookId bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(bookProvider(bookId));
    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(RoutePaths.booksPath);
      }
    }

    return switch (state) {
      BookLoading() => AppPage(
        title: 'Book',
        onBack: back,
        children: const [
          AppLoadingRegion(
            semanticLabel: 'Loading book',
            child: SizedBox(height: 240),
          ),
        ],
      ),
      BookFailed() => AppPage(
        title: 'Book',
        onBack: back,
        children: [
          AppStateView(
            icon: Icons.menu_book_outlined,
            title: 'Book not found',
            message: 'It may no longer be listed.',
            actionLabel: 'Back to books',
            actionStyle: AppStateActionStyle.primary,
            onAction: back,
          ),
        ],
      ),
      BookLoaded(:final book) => AppPage(
        title: 'Book',
        onBack: back,
        children: [
          Container(
            height: 160,
            decoration: BoxDecoration(
              color: context.appColors.primarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.menu_book_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          AppHeading(
            book.title,
            subtitle:
                '${subjectLabel(book.subjectId)} · ${gradeLabel(book.gradeId)}',
          ),
          const SizedBox(height: AppSpacing.s12),
          Wrap(
            spacing: AppSpacing.s12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('${book.price}', style: context.appText.priceLarge),
              AppStatusBadge(
                label: _availability(book.availability),
                tone: _tone(book.availability),
              ),
              if (book.isDemo) const AppDemoBadge(label: 'Demo'),
            ],
          ),
          const SizedBox(height: AppSpacing.s16),
          Text(book.description, style: context.appText.bodyLarge),
          const SizedBox(height: AppSpacing.s16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Sold by', style: context.appText.titleMedium),
                const SizedBox(height: 4),
                Text(book.seller, style: context.appText.bodyLarge),
                if (book.publisher != null)
                  Text(
                    'Publisher: ${book.publisher}',
                    style: context.appText.bodyMedium.copyWith(
                      color: context.appColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          const AppPrimaryButton(
            label: 'Contact seller',
            icon: Icons.call_outlined,
            expand: true,
            onPressed: null,
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            book.isDemo
                ? 'Demo listing: contact is disabled.'
                : 'You pay the seller directly. Thanawia doesn\'t sell books.',
            style: context.appText.caption.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
        ],
      ),
    };
  }
}

/// A card on Home that opens the study books.
class BooksHomeCard extends StatelessWidget {
  const BooksHomeCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sectionGap),
      child: AppCard(
        onTap: () => unawaited(context.push(RoutePaths.booksPath)),
        semanticLabel: 'Study books. Browse study books by subject.',
        child: Row(
          children: [
            Icon(
              Icons.menu_book_outlined,
              color: Theme.of(context).colorScheme.primary,
              size: 32,
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Study books', style: context.appText.titleMedium),
                  Text(
                    'Find the right book for your class',
                    style: context.appText.bodyMedium.copyWith(
                      color: context.appColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

class _BooksSearch extends StatefulWidget {
  const _BooksSearch({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  State<_BooksSearch> createState() => _BooksSearchState();
}

class _BooksSearchState extends State<_BooksSearch> {
  final TextEditingController _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => widget.onChanged(_controller.text));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppSearchField(
      hintText: 'Search books',
      semanticLabel: 'Search books',
      clearLabel: 'Clear search',
      controller: _controller,
    );
  }
}
