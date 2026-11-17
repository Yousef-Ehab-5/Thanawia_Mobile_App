import 'dart:async';

import 'package:flutter/widgets.dart';

/// Keeps the bottom navigation reachable with a keyboard or switch access.
///
/// Each tab page lives in its own navigator. When Tab / Shift+Tab cannot move
/// focus to a control (the page has nothing focusable, or focus would only
/// land on a page's container), focus moves into the bottom navigation
/// instead: Tab to the first tab, Shift+Tab to the last.
///
/// Installed around the whole router (`MaterialApp.router(builder: …)`), so it
/// sees key presses from every page, including when focus rests on a route's
/// own container. The tab shell registers its navigation with
/// [registerNavigation]. Sheets and dialogs are not affected: the redirect
/// only happens while focus is inside the tab shell.
class AppKeyboardTraversal extends StatefulWidget {
  const AppKeyboardTraversal({required this.child, super.key});

  final Widget child;

  /// Registers the focus node that groups the navigation's tabs.
  static void registerNavigation(BuildContext context, FocusNode navigation) {
    context.findAncestorStateOfType<_AppKeyboardTraversalState>()?._navigation =
        navigation;
  }

  /// Removes a registration made with [registerNavigation].
  static void unregisterNavigation(BuildContext context, FocusNode navigation) {
    final state = context.findAncestorStateOfType<_AppKeyboardTraversalState>();
    if (state?._navigation == navigation) state?._navigation = null;
  }

  @override
  State<AppKeyboardTraversal> createState() => _AppKeyboardTraversalState();
}

class _AppKeyboardTraversalState extends State<AppKeyboardTraversal> {
  FocusNode? _navigation;

  void _traverse({required bool forward}) {
    final current = FocusManager.instance.primaryFocus;
    final moved =
        current != null &&
        (forward ? current.nextFocus() : current.previousFocus());
    if (!moved) {
      _focusNavigation(forward: forward);
      return;
    }
    // Focus changes are applied in a microtask; check where focus landed.
    scheduleMicrotask(() {
      if (!mounted) return;
      final landed = FocusManager.instance.primaryFocus;
      if (landed is FocusScopeNode) _focusNavigation(forward: forward);
    });
  }

  void _focusNavigation({required bool forward}) {
    final navigation = _navigation;
    if (navigation == null || navigation.context == null) return;
    final shellScope = navigation.nearestScope;
    final focused = FocusManager.instance.primaryFocus;
    final insideShell =
        focused != null &&
        shellScope != null &&
        (focused == shellScope || focused.ancestors.contains(shellScope));
    if (!insideShell) return;
    final tabs = navigation.traversalDescendants.toList();
    if (tabs.isEmpty) return;
    (forward ? tabs.first : tabs.last).requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Actions(
      actions: <Type, Action<Intent>>{
        NextFocusIntent: CallbackAction<NextFocusIntent>(
          onInvoke: (_) {
            _traverse(forward: true);
            return null;
          },
        ),
        PreviousFocusIntent: CallbackAction<PreviousFocusIntent>(
          onInvoke: (_) {
            _traverse(forward: false);
            return null;
          },
        ),
      },
      child: widget.child,
    );
  }
}
