import 'package:flutter/widgets.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/section_state.dart';

/// Shows one section of a screen for its current [SectionState] (S04 §6): a
/// loading skeleton, an empty card, an error card, or the content. Each section
/// switches on its own, so one failed section never blanks the page.
///
/// The design system keeps no wording: callers pass the builders, usually an
/// `AppLoadingRegion` of skeletons, an `AppStateView` for empty and error
/// (offline when `failure is OfflineFailure`), and the content.
class AppSectionView<T> extends StatelessWidget {
  const AppSectionView({
    required this.state,
    required this.loading,
    required this.empty,
    required this.error,
    required this.data,
    super.key,
  });

  final SectionState<T> state;
  final WidgetBuilder loading;
  final WidgetBuilder empty;
  final Widget Function(BuildContext context, Failure failure) error;
  final Widget Function(BuildContext context, T value) data;

  @override
  Widget build(BuildContext context) => switch (state) {
    SectionLoading<T>() => loading(context),
    SectionEmpty<T>() => empty(context),
    SectionError<T>(:final failure) => error(context, failure),
    SectionData<T>(:final value) => data(context, value),
  };
}
