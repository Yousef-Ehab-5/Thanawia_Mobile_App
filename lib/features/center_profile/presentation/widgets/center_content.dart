import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_listing_cards.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_offering_card.dart';
import 'package:thanawia/design_system/widgets/app_photo.dart';
import 'package:thanawia/design_system/widgets/app_price.dart';
import 'package:thanawia/design_system/widgets/app_rows.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/center_profile_data.dart';
import 'package:thanawia/display/display_formatters.dart' show PriceDisplay;
import 'package:thanawia/features/center_profile/presentation/center_profile_notifier.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// The center profile's content between the detail bar and the action bar (S08
/// §3, §4.2–§4.8). It renders [CenterProfileData] and forwards a few taps; it
/// formats and decides nothing.
class CenterContent extends StatelessWidget {
  const CenterContent({
    required this.data,
    required this.teachersExpanded,
    required this.classesExpanded,
    required this.onChooseBranch,
    required this.onToggleTeachers,
    required this.onToggleClasses,
    required this.onOpenTeacher,
    this.registrationCard,
    this.bookableClasses,
    super.key,
  });

  /// The annual-registration card (prototype), placed under the address.
  final Widget? registrationCard;

  /// The bookable classes (prototype). When given, it replaces the older
  /// "Available classes" list.
  final Widget? bookableClasses;

  final CenterProfileData data;

  /// "See all ({n})" has been used: every teacher shows.
  final bool teachersExpanded;

  /// "See all ({n})" has been used: every class card shows.
  final bool classesExpanded;

  /// Opens the branch sheet.
  final VoidCallback onChooseBranch;
  final VoidCallback onToggleTeachers;
  final VoidCallback onToggleClasses;

  /// Opens a teacher profile route (with this branch pre-selected).
  final ValueChanged<String> onOpenTeacher;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selected = data.selected;
    final unavailable = data.unavailable;
    final description = data.description;
    // Every item is its own screen-reader stop, in the order of S08 §9. Without
    // this, Flutter merges consecutive texts and links into one node.
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.s4),
          _Cover(
            coverA11y: data.coverA11y,
            name: data.name,
            coverUrl: data.coverUrl,
          ),
          const SizedBox(height: AppSpacing.s16),
          if (data.logoUrl case final logo?)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Logo(url: logo),
                const SizedBox(width: AppSpacing.s12),
                Expanded(child: _Name(data: data)),
              ],
            )
          else
            _Name(data: data),
          if (selected != null) ...[
            const SizedBox(height: AppSpacing.s4),
            _AreaRow(label: selected.areaLabel),
          ],
          if (description != null) ...[
            const SizedBox(height: AppSpacing.s8),
            Text(description, style: context.appText.bodyLarge),
          ],
          const SizedBox(height: AppSpacing.s16),
          if (selected != null) ...[
            // Several branches: the selector and its sheet. One branch: a static
            // row with no chevron (S08 §4.4).
            AppSelectorField(
              label: l10n.branchLabel,
              value: selected.name,
              semanticLabel: selected.selectorSemanticLabel,
              onTap: data.hasSeveralBranches ? onChooseBranch : null,
            ),
            if (selected.address != null) ...[
              const SizedBox(height: AppSpacing.s12),
              AppInfoRow(icon: Icons.map_outlined, text: selected.address!),
            ],
            // Verified opening information, exactly as recorded; the row is
            // absent (not empty) when there is none (F8 §3.1).
            if (selected.openingInformation != null) ...[
              const SizedBox(height: AppSpacing.s8),
              Semantics(
                container: true,
                label: selected.openingInformationSemanticLabel,
                excludeSemantics: true,
                child: AppInfoRow(
                  icon: Icons.schedule_outlined,
                  text: selected.openingInformation!,
                ),
              ),
            ],
            if (registrationCard != null) ...[
              const SizedBox(height: AppSpacing.sectionGap),
              registrationCard!,
            ],
            ?bookableClasses,
            const SizedBox(height: AppSpacing.sectionGap),
            _TeachersSection(
              teachers: selected.teachers,
              expanded: teachersExpanded,
              onToggle: onToggleTeachers,
              onOpenTeacher: onOpenTeacher,
            ),
            if (bookableClasses == null) ...[
              const SizedBox(height: AppSpacing.sectionGap),
              _ClassesSection(
                classes: selected.classes,
                expanded: classesExpanded,
                onToggle: onToggleClasses,
                onOpenTeacher: onOpenTeacher,
              ),
            ],
            const SizedBox(height: AppSpacing.sectionGap),
            _ScheduleSection(slots: selected.slots),
            if (selected.lastVerifiedLabel != null) ...[
              const SizedBox(height: AppSpacing.s12),
              AppVerifiedLine(label: selected.lastVerifiedLabel!),
            ],
          ] else if (unavailable != null) ...[
            // The branch that was asked for is gone: say so (without naming it),
            // show nothing from another branch, and let the student choose.
            AppSelectorField(
              label: l10n.branchLabel,
              value: unavailable.placeholder,
              semanticLabel: unavailable.selectorSemanticLabel,
              isPlaceholder: true,
              onTap: onChooseBranch,
            ),
            const SizedBox(height: AppSpacing.s12),
            AppStateView(
              compact: true,
              icon: Icons.location_off_outlined,
              title: unavailable.notice,
              actionLabel: l10n.chooseBranchTitle,
              onAction: onChooseBranch,
            ),
          ],
        ],
      ),
    );
  }
}

/// The cover, 3:1 at the full content width with radius 12 (S08 §4.2): the
/// neutral placeholder until covers are authorized (D6).
class _Cover extends StatelessWidget {
  const _Cover({required this.coverA11y, required this.name, this.coverUrl});

  /// The cover photograph's web address, or null.
  final String? coverUrl;

  final String coverA11y;

  /// The center's name, which the illustrated building is drawn from.
  final String name;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: coverA11y,
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.medium),
        child: AspectRatio(
          aspectRatio: 3,
          child: AppPhoto(
            url: coverUrl,
            placeholder: AppPhotoPlaceholder(
              icon: Icons.apartment_outlined,
              iconSize: 48,
              seed: name,
            ),
          ),
        ),
      ),
    );
  }
}

/// The center's logo beside its name, whole. Decorative: the name says who.
class _Logo extends StatelessWidget {
  const _Logo({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSpacing.s48,
      height: AppSpacing.s48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.medium),
        border: Border.all(color: context.appColors.border),
      ),
      child: AppPhoto(
        url: url,
        whole: true,
        placeholder: const AppPhotoPlaceholder(
          icon: Icons.apartment_outlined,
          iconSize: 24,
        ),
      ),
    );
  }
}

/// "Horizon Learning Center [Demo]" (S08 §4.3).
class _Name extends StatelessWidget {
  const _Name({required this.data});

  final CenterProfileData data;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: AppSpacing.s8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Semantics(
          header: true,
          child: Text(data.name, style: context.appText.display),
        ),
        if (data.isDemo) AppDemoBadge(label: l10n.demoChip),
      ],
    );
  }
}

/// The area of the selected branch under the name (S08 §4.3, C-3).
class _AreaRow extends StatelessWidget {
  const _AreaRow({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Icon(
            Icons.location_on_outlined,
            size: 22,
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(width: AppSpacing.s8),
        Expanded(child: Text(label, style: context.appText.bodyLarge)),
      ],
    );
  }
}

/// "Teachers at this branch" with "See all ({n})" / "Show fewer" (S08 §4.5,
/// C-1): two rows, the rest expand in place.
class _TeachersSection extends StatelessWidget {
  const _TeachersSection({
    required this.teachers,
    required this.expanded,
    required this.onToggle,
    required this.onOpenTeacher,
  });

  final List<TeacherRowData> teachers;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<String> onOpenTeacher;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canExpand = teachers.length > centerTeachersCollapsed;
    final shown = expanded || !canExpand
        ? teachers
        : teachers.take(centerTeachersCollapsed).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: l10n.teachersAtBranchTitle,
          actionLabel: !canExpand
              ? null
              : expanded
              ? l10n.showFewer
              : l10n.seeAllCount(teachers.length),
          actionSemanticLabel: expanded
              ? l10n.showFewerTeachersA11y
              : l10n.seeAllTeachersAtBranchA11y(teachers.length),
          onAction: onToggle,
        ),
        const SizedBox(height: AppSpacing.sectionTitleGap),
        if (teachers.isEmpty)
          AppStateView(
            compact: true,
            icon: Icons.person_search_outlined,
            title: l10n.noTeachersAtBranchTitle,
            message: l10n.noTeachersAtBranchBody,
          )
        else
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.s12),
            _TeacherRow(row: shown[i], onOpen: onOpenTeacher),
          ],
      ],
    );
  }
}

class _TeacherRow extends StatelessWidget {
  const _TeacherRow({required this.row, required this.onOpen});

  final TeacherRowData row;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final price = row.price;
    return AppTeacherRowCard(
      imageUrl: row.photoUrl,
      name: row.name,
      subject: row.subject,
      price: price == null
          ? null
          : AppPriceValue(
              amount: price.amount,
              unit: price.unit,
              semanticLabel: price.semanticLabel,
            ),
      demoLabel: row.isDemo ? l10n.demoChip : null,
      semanticLabel: row.semanticLabel,
      onTap: () => onOpen(row.route),
    );
  }
}

/// "Available classes": one card per offering at the selected branch, three
/// shown and the rest expanded in place with "See all ({n})" (F8 §4).
class _ClassesSection extends StatelessWidget {
  const _ClassesSection({
    required this.classes,
    required this.expanded,
    required this.onToggle,
    required this.onOpenTeacher,
  });

  final List<AvailableClassData> classes;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<String> onOpenTeacher;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canExpand = classes.length > centerClassesCollapsed;
    final shown = expanded || !canExpand
        ? classes
        : classes.take(centerClassesCollapsed).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: l10n.availableClassesTitle,
          actionLabel: !canExpand
              ? null
              : expanded
              ? l10n.showFewer
              : l10n.seeAllCount(classes.length),
          actionSemanticLabel: expanded
              ? l10n.showFewerClassesA11y
              : l10n.seeAllClassesA11y(classes.length),
          onAction: onToggle,
        ),
        const SizedBox(height: AppSpacing.sectionTitleGap),
        if (classes.isEmpty)
          AppStateView(
            compact: true,
            icon: Icons.school_outlined,
            title: l10n.noClassesAtBranchTitle,
            message: l10n.noClassesAtBranchBody,
          )
        else
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.s12),
            AppOfferingCard(
              teacherName: shown[i].teacherName,
              subject: shown[i].subject,
              gradesLabel: shown[i].gradesLabel,
              groupLabel: shown[i].groupLabel,
              scheduleRows: shown[i].scheduleRows,
              scheduleUnavailableLabel: shown[i].scheduleUnavailable
                  ? l10n.branchScheduleUnavailableTitle
                  : null,
              price: _price(shown[i].price),
              priceUnavailableLabel: shown[i].priceUnavailable
                  ? l10n.priceUnavailable
                  : null,
              verifiedLabel: shown[i].verifiedLabel,
              demoLabel: shown[i].isDemo ? l10n.demoChip : null,
              semanticLabel: shown[i].semanticLabel,
              onTap: () => onOpenTeacher(shown[i].route),
            ),
          ],
      ],
    );
  }

  static AppPriceValue? _price(PriceDisplay? price) => price == null
      ? null
      : AppPriceValue(
          amount: price.amount,
          unit: price.unit,
          semanticLabel: price.semanticLabel,
        );
}

/// "Weekly schedule": every current slot at the selected branch (S08 §4.6).
class _ScheduleSection extends StatelessWidget {
  const _ScheduleSection({required this.slots});

  final List<SlotTileData> slots;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(title: l10n.weeklyScheduleTitle),
        const SizedBox(height: AppSpacing.sectionTitleGap),
        if (slots.isEmpty)
          AppStateView(
            compact: true,
            icon: Icons.event_busy_outlined,
            title: l10n.branchScheduleUnavailableTitle,
            message: l10n.branchScheduleUnavailableBody,
          )
        else
          for (var i = 0; i < slots.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.s12),
            AppScheduleTile(title: slots[i].title, subtitle: slots[i].detail),
          ],
      ],
    );
  }
}

/// Skeletons while the profile loads (S08 §7): cover, name, area, description,
/// selector and two row cards.
class CenterSkeleton extends StatelessWidget {
  const CenterSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: AppSpacing.s4),
        AspectRatio(
          aspectRatio: 3,
          child: AppSkeleton(height: double.infinity, radius: AppRadii.medium),
        ),
        SizedBox(height: AppSpacing.s16),
        AppSkeleton(width: 240, height: 32),
        SizedBox(height: AppSpacing.s8),
        AppSkeleton(width: 140, height: 20),
        SizedBox(height: AppSpacing.s8),
        AppSkeleton(height: 16),
        SizedBox(height: AppSpacing.s8),
        AppSkeleton(width: 220, height: 16),
        SizedBox(height: AppSpacing.s16),
        AppSkeleton(height: 48, radius: AppRadii.medium),
        SizedBox(height: AppSpacing.sectionGap),
        AppSkeleton(height: 80, radius: AppRadii.medium),
        SizedBox(height: AppSpacing.s12),
        AppSkeleton(height: 80, radius: AppRadii.medium),
      ],
    );
  }
}
