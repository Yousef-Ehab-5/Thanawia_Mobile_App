import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where a dashboard is: the section, its view choices and the open record.
///
/// The browser address mirrors it (`#/teachers?filter=suspended&id=…`), so a
/// browser refresh, a bookmark and Back/Forward return to the same place.
/// Only ids and view choices are kept here: never a password, a code or what
/// was typed into a form. The server checks every read again, whatever the
/// address says.
@immutable
final class DashboardLocation {
  const DashboardLocation([this.section = '', this.params = const {}]);

  /// Anything unknown in a typed or stale address is dropped.
  factory DashboardLocation.parse(Uri uri) {
    final segments = uri.pathSegments.where((s) => s.isNotEmpty);
    final section = segments.isEmpty ? '' : segments.first;
    return DashboardLocation(
      _word.hasMatch(section) ? section : '',
      Map.unmodifiable({
        for (final e in uri.queryParameters.entries)
          if (keys.contains(e.key) &&
              e.value.isNotEmpty &&
              e.value.length <= 120)
            e.key: e.value,
      }),
    );
  }

  static final _word = RegExp(r'^[a-zA-Z]{1,40}$');

  /// The view choices an address may carry.
  static const keys = {
    'id', 'q', 'filter', 'page', 'role', 'center', 'teacher', 'view', //
  };

  final String section;
  final Map<String, String> params;

  String? get id => params['id'];

  Uri get uri => Uri(
    path: '/$section',
    queryParameters: params.isEmpty
        ? null
        : {for (final k in params.keys.toList()..sort()) k: params[k]!},
  );

  /// This location with [changes] applied (a null or empty value removes).
  DashboardLocation change(Map<String, String?> changes) {
    final next = {...params};
    for (final e in changes.entries) {
      final v = e.value;
      if (v == null || v.isEmpty) {
        next.remove(e.key);
      } else {
        next[e.key] = v;
      }
    }
    return DashboardLocation(section, Map.unmodifiable(next));
  }

  @override
  bool operator ==(Object other) =>
      other is DashboardLocation && other.uri == uri;

  @override
  int get hashCode => uri.hashCode;

  @override
  String toString() => uri.toString();
}

/// The one place the dashboard's location lives.
final dashboardLocationProvider =
    NotifierProvider<DashboardLocationNotifier, DashboardLocation>(
      DashboardLocationNotifier.new,
    );

class DashboardLocationNotifier extends Notifier<DashboardLocation> {
  @override
  DashboardLocation build() => const DashboardLocation();

  void go(DashboardLocation location) => state = location;

  void change(Map<String, String?> changes) => state = state.change(changes);

  /// Sign-out: the next account starts at the first page.
  void clear() => state = const DashboardLocation();
}

class _Parser extends RouteInformationParser<DashboardLocation> {
  const _Parser();

  // A real future: the location is applied after the first build, never
  // during it.
  @override
  Future<DashboardLocation> parseRouteInformation(
    RouteInformation information,
  ) async => DashboardLocation.parse(information.uri);

  @override
  RouteInformation restoreRouteInformation(DashboardLocation configuration) =>
      RouteInformation(uri: configuration.uri);
}

class _Delegate extends RouterDelegate<DashboardLocation>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<DashboardLocation> {
  _Delegate(this._container, this._home) {
    _subscription = _container.listen(
      dashboardLocationProvider,
      (_, _) => notifyListeners(),
    );
  }

  final ProviderContainer _container;
  final Widget _home;
  late final ProviderSubscription<DashboardLocation> _subscription;

  @override
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  @override
  DashboardLocation get currentConfiguration =>
      _container.read(dashboardLocationProvider);

  @override
  Future<void> setNewRoutePath(DashboardLocation configuration) async =>
      _container.read(dashboardLocationProvider.notifier).go(configuration);

  @override
  Widget build(BuildContext context) => Navigator(
    key: navigatorKey,
    pages: [MaterialPage<void>(child: _home)],
    // The one page is never removed: dialogs are pushed above it.
    onDidRemovePage: (_) {},
  );

  @override
  void dispose() {
    _subscription.close();
    super.dispose();
  }
}

/// The app frame of a dashboard: Material with the address mirrored.
class DashboardRouterApp extends ConsumerStatefulWidget {
  const DashboardRouterApp({
    required this.title,
    required this.theme,
    required this.darkTheme,
    required this.home,
    super.key,
  });

  final String title;
  final ThemeData theme;
  final ThemeData darkTheme;
  final Widget home;

  @override
  ConsumerState<DashboardRouterApp> createState() => _DashboardRouterAppState();
}

class _DashboardRouterAppState extends ConsumerState<DashboardRouterApp> {
  _Delegate? _delegate;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _delegate ??= _Delegate(
      ProviderScope.containerOf(context, listen: false),
      widget.home,
    );
  }

  @override
  void dispose() {
    _delegate?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: widget.title,
    debugShowCheckedModeBanner: false,
    theme: widget.theme,
    darkTheme: widget.darkTheme,
    // No theme setting yet: the dark theme is prepared and tested only.
    themeMode: ThemeMode.light,
    routeInformationParser: const _Parser(),
    routerDelegate: _delegate,
  );
}

/// Opens the dialog of the record the address names, and closes it when the
/// address stops naming it (Back, another section, sign-out).
class RecordDialogHost extends ConsumerStatefulWidget {
  const RecordDialogHost({
    required this.id,
    required this.dialog,
    required this.child,
    super.key,
  });

  /// The record to show now (null: none).
  final String? id;

  /// The dialog of that record.
  final Widget Function(BuildContext context, String id) dialog;
  final Widget child;

  @override
  ConsumerState<RecordDialogHost> createState() => _RecordDialogHostState();
}

class _RecordDialogHostState extends ConsumerState<RecordDialogHost> {
  String? _shown;
  Route<void>? _route;
  NavigatorState? _navigator;

  @override
  void initState() {
    super.initState();
    _later();
  }

  @override
  void didUpdateWidget(RecordDialogHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.id != _shown) _later();
  }

  void _later() => WidgetsBinding.instance.addPostFrameCallback((_) => _sync());

  void _sync() {
    if (!mounted || widget.id == _shown) return;
    _close();
    final id = widget.id;
    if (id == null) return;
    _shown = id;
    final navigator = _navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<void>(
      context: navigator.context,
      builder: (context) => widget.dialog(context, id),
    );
    _route = route;
    unawaited(
      navigator.push(route).then((_) {
        // Closed by the reader (not replaced by this host).
        if (!mounted || !identical(_route, route)) return;
        _route = null;
        _shown = null;
        ref.read(dashboardLocationProvider.notifier).change({'id': null});
      }),
    );
  }

  void _close() {
    final route = _route;
    _route = null;
    _shown = null;
    if (route != null && route.isActive) _navigator?.removeRoute(route);
  }

  @override
  void dispose() {
    // A dialog must not stay over the sign-in screen.
    final route = _route;
    final navigator = _navigator;
    _route = null;
    if (route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive && (navigator?.mounted ?? false)) {
          navigator!.removeRoute(route);
        }
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
