import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/models/contact_channel.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_action_bar.dart';
import 'package:thanawia/design_system/widgets/app_action_bar_placement.dart';
import 'package:thanawia/design_system/widgets/app_action_sheet.dart';
import 'package:thanawia/design_system/widgets/app_choice_sheet.dart';
import 'package:thanawia/design_system/widgets/app_detail_bar.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/display/center_profile_data.dart';
import 'package:thanawia/display/contact_sheet.dart';
import 'package:thanawia/display/launch_outcome.dart';
import 'package:thanawia/display/teacher_profile_data.dart'
    show ActionState, ProfileActions;
import 'package:thanawia/features/center_profile/presentation/center_profile_notifier.dart';
import 'package:thanawia/features/center_profile/presentation/widgets/center_content.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// Center profile (S08): what happens at each branch of a center: who teaches
/// there, what it costs, when classes run, where it is, and how to reach it. It
/// opens above the tab bar.
///
/// This View renders [CenterProfileState] and forwards taps to
/// [CenterProfileNotifier] (ADR-001). Choosing another branch rebuilds the
/// area, address, teachers, prices, schedule, verification line and actions
/// together in the ViewModel (FR-1); the View never mixes branches. A branch
/// that was asked for but is not published is never replaced by another (C-5).
///
/// The Contact / Directions bar follows the same placement rule as the teacher
/// profile (T-3): fixed at the bottom, or at the end of the content when it
/// would take more than 35% of the screen.
class CenterProfileScreen extends ConsumerStatefulWidget {
  const CenterProfileScreen({
    required this.centerId,
    this.branchId,
    this.registrationCard,
    this.bookableClasses,
    super.key,
  });

  /// The registration card and the bookable classes, built by the router so
  /// this feature never imports another (ADR-001). The classes follow the
  /// selected branch (R1: switching the branch replaces the classes).
  final Widget? registrationCard;
  final Widget Function(BranchId? branch)? bookableClasses;

  final CenterId centerId;

  /// The branch to open on, if the link names one.
  final BranchId? branchId;

  @override
  ConsumerState<CenterProfileScreen> createState() =>
      _CenterProfileScreenState();
}

class _CenterProfileScreenState extends ConsumerState<CenterProfileScreen> {
  /// Where the action bar is, so messages float above it (D-1).
  final ActionBarAnchor _anchor = ActionBarAnchor();

  CenterProfileRequest get _request =>
      CenterProfileRequest(widget.centerId, widget.branchId);

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      // Opened by a link: there is no page to go back to.
      context.go(RoutePaths.homePath);
    }
  }

  Future<void> _refresh() async {
    final messenger = ScaffoldMessenger.of(context);
    final message = AppLocalizations.of(context).refreshFailed;
    final ok = await ref
        .read(centerProfileProvider(_request).notifier)
        .refresh();
    if (!ok) showAppSnackBar(messenger, message, above: _anchor);
  }

  Future<void> _chooseBranch(CenterProfileData data) async {
    final l10n = AppLocalizations.of(context);
    final chosen = await showAppChoiceSheet<BranchId>(
      context: context,
      title: l10n.chooseBranchTitle,
      closeLabel: l10n.closeBranchOptions,
      // At large text the sheet opens full height, below the status bar.
      fillHeightAtLargeText: true,
      selected: data.selected?.branchId,
      options: [
        for (final branch in data.branches)
          AppChoiceOption(
            value: branch.id,
            label: branch.name,
            subtitle: branch.areaLabel,
            icon: Icons.account_balance_outlined,
          ),
      ],
    );
    if (chosen == null || !mounted) return;
    final selected = ref
        .read(centerProfileProvider(_request).notifier)
        .selectBranch(chosen);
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

  /// Opens the contact sheet, then hands the chosen channel to the phone's own
  /// application through the ViewModel. A failed hand-off shows the approved
  /// message (addendum §5); the sheet is already closed, so the student can
  /// open it again and try another option.
  Future<void> _openContact(ContactSheetData sheet) async {
    final messenger = ScaffoldMessenger.of(context);
    final chosen = await showAppActionSheet<ContactOptionData>(
      context: context,
      title: sheet.title,
      closeLabel: sheet.closeLabel,
      // At large text the sheet opens full height, below the status bar.
      fillHeightAtLargeText: true,
      options: [
        for (final option in sheet.options)
          AppActionOption(
            value: option,
            label: option.label,
            subtitle: option.number,
            semanticLabel: option.semanticLabel,
            icon: option.kind == ContactChannelKind.call
                ? Icons.call_outlined
                : Icons.chat_outlined,
          ),
      ],
    );
    if (chosen == null || !mounted) return;
    final outcome = await ref
        .read(centerProfileProvider(_request).notifier)
        .openContact(chosen);
    if (outcome == LaunchOutcome.failed) {
      showAppSnackBar(messenger, chosen.failureMessage, above: _anchor);
    }
  }

  /// Asks the maps application for directions to the verified address, through
  /// the ViewModel. A failed hand-off shows the approved message (addendum §5).
  Future<void> _openDirections(ProfileActions actions) async {
    final destination = actions.directionsDestination;
    final failure = actions.directionsFailureMessage;
    if (destination == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final outcome = await ref
        .read(centerProfileProvider(_request).notifier)
        .openDirections(destination);
    if (outcome == LaunchOutcome.failed && failure != null) {
      showAppSnackBar(messenger, failure, above: _anchor);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(centerProfileProvider(_request));
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppDetailBar(
              backLabel: l10n.back,
              onBack: _back,
              title: l10n.centerProfileTitle,
            ),
            Expanded(child: _body(context, l10n, state)),
          ],
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    AppLocalizations l10n,
    CenterProfileState state,
  ) {
    final notifier = ref.read(centerProfileProvider(_request).notifier);
    return switch (state) {
      CenterProfileLoading() => _scrolling(
        AppLoadingRegion(
          semanticLabel: l10n.loadingCenterA11y,
          child: const CenterSkeleton(),
        ),
      ),
      CenterProfileFailed(:final isOffline) => _scrolling(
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
                message: l10n.centerErrorBody,
                actionLabel: l10n.tryAgain,
                actionStyle: AppStateActionStyle.primary,
                onAction: () => unawaited(notifier.retry()),
              ),
      ),
      CenterNotListed() => _scrolling(
        AppStateView(
          icon: Icons.domain_disabled_outlined,
          title: l10n.centerNotListedTitle,
          message: l10n.centerNotListedBody,
          actionLabel: l10n.backToExplore,
          actionStyle: AppStateActionStyle.primary,
          onAction: () => context.go(RoutePaths.explorePath),
        ),
      ),
      CenterProfileLoaded(
        :final data,
        :final teachersExpanded,
        :final classesExpanded,
      ) =>
        _loaded(context, data, teachersExpanded, classesExpanded, notifier),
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

  Widget _loaded(
    BuildContext context,
    CenterProfileData data,
    bool teachersExpanded,
    bool classesExpanded,
    CenterProfileNotifier notifier,
  ) {
    return AppActionBarPlacement(
      anchor: _anchor,
      bar: _actionBar(data.actions),
      contentBuilder: (context, barAtEnd) => RefreshIndicator(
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
                CenterContent(
                  data: data,
                  teachersExpanded: teachersExpanded,
                  classesExpanded: classesExpanded,
                  onChooseBranch: () => unawaited(_chooseBranch(data)),
                  onToggleTeachers: notifier.toggleTeachers,
                  onToggleClasses: notifier.toggleClasses,
                  onOpenTeacher: (route) => unawaited(context.push(route)),
                  registrationCard: widget.registrationCard,
                  bookableClasses: widget.bookableClasses?.call(
                    data.selected?.branchId,
                  ),
                ),
              ),
            ),
            // Too tall to stay fixed: the bar ends the content (T-3).
            ?barAtEnd,
          ],
        ),
      ),
    );
  }

  /// The bar for the selected branch, or `null` when there is nothing to show
  /// (no branch selected yet).
  ///
  /// The actions that open an application. **Contact** (Call, WhatsApp) is
  /// enabled for a real listing that has a verified channel, and opens the
  /// contact sheet. **Directions** is enabled for a real in-person listing whose
  /// branch has a verified address, and asks the maps application for directions
  /// to it. Demo listings are disabled by rule (DS-1…DS-9): they have no contact
  /// sheet and no destination, so nothing can be launched for them.
  Widget? _actionBar(ProfileActions actions) {
    final contact = actions.contact == ActionState.hidden
        ? null
        : AppBarAction(
            label: actions.contactLabel!,
            icon: Icons.chat_bubble_outline,
            semanticLabel: actions.contactSemanticLabel,
            onPressed:
                actions.contact == ActionState.enabled &&
                    actions.contactSheet != null
                ? () => unawaited(_openContact(actions.contactSheet!))
                : null,
          );
    final directions = actions.directions == ActionState.hidden
        ? null
        : AppBarAction(
            label: actions.directionsLabel!,
            icon: Icons.navigation_outlined,
            semanticLabel: actions.directionsSemanticLabel,
            onPressed:
                actions.directions == ActionState.enabled &&
                    actions.directionsDestination != null
                ? () => unawaited(_openDirections(actions))
                : null,
          );
    final primary = contact ?? directions;
    final secondary = contact != null ? directions : null;
    if (primary == null && actions.note == null) return null;
    return AppActionBar(
      primary: primary,
      secondary: secondary,
      note: actions.note,
    );
  }
}
