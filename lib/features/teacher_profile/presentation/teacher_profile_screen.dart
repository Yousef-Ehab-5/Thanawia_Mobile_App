import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_action_bar.dart';
import 'package:thanawia/design_system/widgets/app_choice_sheet.dart';
import 'package:thanawia/design_system/widgets/app_detail_bar.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/display/teacher_profile_data.dart';
import 'package:thanawia/features/teacher_profile/presentation/teacher_profile_notifier.dart';
import 'package:thanawia/features/teacher_profile/presentation/widgets/profile_content.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// Teacher profile (S07): what a teacher teaches, where, when and for how much,
/// and how current that is. It opens above the tab bar.
///
/// This View renders [TeacherProfileState] and forwards taps to
/// [TeacherProfileNotifier] (ADR-001). Choosing another teaching location
/// rebuilds the card, schedule, prices, verification line and actions together
/// in the ViewModel (FR-1); the View never mixes locations.
///
/// **Action bar placement (T-3):** the Contact / Directions bar is sticky at the
/// bottom. If it would take more than 35% of the screen height (200% text on a
/// small phone) it moves to the end of the content, so the profile stays
/// readable.
class TeacherProfileScreen extends ConsumerStatefulWidget {
  const TeacherProfileScreen({
    required this.teacherId,
    this.location,
    super.key,
  });

  final TeacherId teacherId;

  /// The location to open on (a branch or Online), if the link names one.
  final TeachingLocation? location;

  @override
  ConsumerState<TeacherProfileScreen> createState() =>
      _TeacherProfileScreenState();
}

class _TeacherProfileScreenState extends ConsumerState<TeacherProfileScreen> {
  /// The action bar's measured height, for the 35% rule (T-3).
  double _barHeight = 0;

  /// The largest share of the screen the sticky bar may take.
  static const double _maxBarShare = 0.35;

  TeacherProfileRequest get _request =>
      TeacherProfileRequest(widget.teacherId, widget.location);

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      // Opened by a link: there is no page to go back to.
      context.go(RoutePaths.homePath);
    }
  }

  void _onBarSize(Size size) {
    if ((size.height - _barHeight).abs() < 0.5 || !mounted) return;
    setState(() => _barHeight = size.height);
  }

  Future<void> _refresh() async {
    final messenger = ScaffoldMessenger.of(context);
    final message = AppLocalizations.of(context).refreshFailed;
    final ok = await ref
        .read(teacherProfileProvider(_request).notifier)
        .refresh();
    if (!ok) messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _chooseLocation(TeacherProfileData data) async {
    final l10n = AppLocalizations.of(context);
    final chosen = await showAppChoiceSheet<String>(
      context: context,
      title: l10n.chooseLocationTitle,
      closeLabel: l10n.closeLocationOptions,
      // At large text the sheet opens full height, below the status bar.
      fillHeightAtLargeText: true,
      selected: data.selected?.locationId,
      options: [
        for (final option in data.locations)
          AppChoiceOption(
            value: option.id,
            label: option.title,
            subtitle: option.subtitle,
            icon: option.isOnline
                ? Icons.laptop_outlined
                : Icons.account_balance_outlined,
          ),
      ],
    );
    if (chosen == null || !mounted) return;
    final selected = ref
        .read(teacherProfileProvider(_request).notifier)
        .selectLocation(chosen);
    if (selected != null) {
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          selected.announcement,
          Directionality.of(context),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(teacherProfileProvider(_request));
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppDetailBar(backLabel: l10n.back, onBack: _back),
            Expanded(child: _body(context, l10n, state)),
          ],
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    AppLocalizations l10n,
    TeacherProfileState state,
  ) {
    final notifier = ref.read(teacherProfileProvider(_request).notifier);
    return switch (state) {
      ProfileLoading() => _scrolling(
        AppLoadingRegion(
          semanticLabel: l10n.loadingProfileA11y,
          child: const ProfileSkeleton(),
        ),
      ),
      ProfileFailed(:final isOffline) => _scrolling(
        isOffline
            ? AppStateView(
                icon: Icons.wifi_off_outlined,
                title: l10n.offlineTitle,
                message: l10n.offlineBody,
                actionLabel: l10n.tryAgain,
                actionStyle: AppStateActionStyle.primary,
                onAction: () => unawaited(notifier.retry()),
              )
            : AppStateView(
                icon: Icons.error_outline,
                tone: AppStateTone.error,
                title: l10n.errorTitle,
                message: l10n.profileErrorBody,
                actionLabel: l10n.tryAgain,
                actionStyle: AppStateActionStyle.primary,
                onAction: () => unawaited(notifier.retry()),
              ),
      ),
      ProfileNotListed() => _scrolling(
        AppStateView(
          icon: Icons.person_off_outlined,
          title: l10n.teacherNotListedTitle,
          message: l10n.teacherNotListedBody,
          actionLabel: l10n.backToExplore,
          actionStyle: AppStateActionStyle.primary,
          onAction: () => context.go(RoutePaths.explorePath),
        ),
      ),
      ProfileLoaded(:final data) => _loaded(context, data),
    };
  }

  /// A scrollable page with the content centered at the readable width.
  Widget _scrolling(Widget child) => ListView(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
    children: [_centered(child)],
  );

  Widget _centered(Widget child) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
      child: child,
    ),
  );

  Widget _loaded(BuildContext context, TeacherProfileData data) {
    final bar = _actionBar(data.actions);
    final barInContent =
        _barHeight > _maxBarShare * MediaQuery.sizeOf(context).height;
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.pageMargin,
                    0,
                    AppSpacing.pageMargin,
                    AppSpacing.sectionGap,
                  ),
                  child: _centered(
                    ProfileContent(
                      data: data,
                      onChooseLocation: () => unawaited(_chooseLocation(data)),
                      onOpenCenter: (route) => unawaited(context.push(route)),
                    ),
                  ),
                ),
                // Too tall to stay sticky: the bar ends the content (T-3).
                if (bar != null && barInContent) bar,
              ],
            ),
          ),
        ),
        if (bar != null && !barInContent) bar,
      ],
    );
  }

  /// The bar for the selected location, or `null` when it has nothing to show.
  ///
  /// The actions that can open an app (Call, WhatsApp, maps) arrive in Phase 5
  /// with `url_launcher`; until then nothing here opens anything. Demo
  /// listings, the only listings in Milestone 1, keep both buttons disabled
  /// (DS-1…DS-9).
  Widget? _actionBar(ProfileActions actions) {
    final contact = actions.contact == ActionState.hidden
        ? null
        : AppBarAction(
            label: actions.contactLabel!,
            icon: Icons.chat_bubble_outline,
            semanticLabel: actions.contactSemanticLabel,
            onPressed: actions.contact == ActionState.enabled ? _noop : null,
          );
    final directions = actions.directions == ActionState.hidden
        ? null
        : AppBarAction(
            label: actions.directionsLabel!,
            icon: Icons.navigation_outlined,
            semanticLabel: actions.directionsSemanticLabel,
            onPressed: actions.directions == ActionState.enabled ? _noop : null,
          );
    final primary = contact ?? directions;
    final secondary = contact != null ? directions : null;
    if (primary == null && actions.note == null) return null;
    return _MeasuredSize(
      onSize: _onBarSize,
      child: AppActionBar(
        primary: primary,
        secondary: secondary,
        note: actions.note,
      ),
    );
  }

  static void _noop() {}
}

/// Reports its child's size after layout, so the screen can apply the 35% rule
/// (T-3). The child is laid out at the same width wherever it sits, so the
/// measured height does not change when the bar moves.
class _MeasuredSize extends StatefulWidget {
  const _MeasuredSize({required this.onSize, required this.child});

  final ValueChanged<Size> onSize;
  final Widget child;

  @override
  State<_MeasuredSize> createState() => _MeasuredSizeState();
}

class _MeasuredSizeState extends State<_MeasuredSize> {
  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final size = context.size;
      if (size != null) widget.onSize(size);
    });
    return widget.child;
  }
}
