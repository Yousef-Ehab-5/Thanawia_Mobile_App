import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/models/favorite_ref.dart';
import '../../../../l10n/app_localizations.dart';
import '../../application/favorites_controller.dart';

/// Heart toggle for a teacher or center listing.
class FavoriteButton extends ConsumerWidget {
  const FavoriteButton({required this.target, super.key});

  final FavoriteRef target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isFavorite = ref.watch(isFavoriteProvider(target));
    return IconButton(
      tooltip: isFavorite ? l10n.favoriteRemove : l10n.favoriteAdd,
      isSelected: isFavorite,
      icon: const Icon(Icons.favorite_outline),
      selectedIcon: Icon(
        Icons.favorite,
        color: Theme.of(context).colorScheme.error,
      ),
      onPressed: () {
        final controller = ref.read(favoritesControllerProvider.notifier);
        unawaited(
          controller.toggle(target).catchError((
            Object error,
            StackTrace stack,
          ) {
            FlutterError.reportError(
              FlutterErrorDetails(exception: error, stack: stack),
            );
          }),
        );
      },
    );
  }
}
