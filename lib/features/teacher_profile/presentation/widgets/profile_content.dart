import 'package:flutter/material.dart';

import 'package:thanawia/data/models/teacher_link.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_photo.dart';
import 'package:thanawia/design_system/widgets/app_price.dart';
import 'package:thanawia/design_system/widgets/app_price_unavailable.dart';
import 'package:thanawia/design_system/widgets/app_rows.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/display/teacher_profile_data.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// The profile's content between the detail bar and the action bar (S07 §3,
/// §4.2–§4.7, §4.10). It renders [TeacherProfileData] and forwards taps; it
/// formats and decides nothing. Sections with nothing recorded are not shown.
class ProfileContent extends StatelessWidget {
  const ProfileContent({
    required this.data,
    required this.onChooseLocation,
    required this.onOpenCenter,
    required this.onSelectTab,
    required this.onOpenLink,
    super.key,
  });

  final TeacherProfileData data;

  final ValueChanged<ClassTab> onSelectTab;
  final ValueChanged<ProfileLink> onOpenLink;

  /// Opens the location sheet.
  final VoidCallback onChooseLocation;

  /// Opens the center profile on the selected branch.
  final ValueChanged<String> onOpenCenter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selected = data.selected;
    final unavailable = data.unavailable;
    final about = data.about;
    final platform = data.platform;
    final hasAbout =
        about != null ||
        data.experience != null ||
        data.qualifications != null ||
        data.subjectsLabel != null;
    // Every item is its own screen-reader stop, in the order of S07 §9. Without
    // this, Flutter merges consecutive texts into one node.
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.s4),
          _Hero(
            photoA11y: data.photoA11y,
            name: data.name,
            photoUrl: data.photoUrl,
          ),
          const SizedBox(height: AppSpacing.s16),
          _NameAndSubtitle(data: data),
          if (hasAbout) ...[
            const SizedBox(height: AppSpacing.sectionGap),
            _Heading(l10n.aboutTitle),
            if (about != null) ...[
              const SizedBox(height: AppSpacing.s8),
              Text(about, style: context.appText.bodyLarge),
            ],
            if (data.subjectsLabel != null)
              _Fact(l10n.teacherSubjectsTitle, data.subjectsLabel!),
            if (data.experience != null)
              _Fact(l10n.teacherExperienceTitle, data.experience!),
            if (data.qualifications != null)
              _Fact(l10n.teacherQualificationsTitle, data.qualifications!),
            if (data.experience != null || data.qualifications != null) ...[
              const SizedBox(height: AppSpacing.s8),
              Text(
                l10n.teacherOwnWords,
                style: context.appText.caption.copyWith(
                  color: context.appColors.textSecondary,
                ),
              ),
            ],
          ],
          if (data.links.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sectionGap),
            _Heading(l10n.officialLinksTitle),
            const SizedBox(height: AppSpacing.s8),
            for (final link in data.links)
              _LinkRow(link: link, onTap: () => onOpenLink(link)),
          ],
          if (platform != null) ...[
            const SizedBox(height: AppSpacing.sectionGap),
            _PlatformCard(link: platform, onTap: () => onOpenLink(platform)),
          ],
          if (data.tabs.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sectionGap),
            _Heading(l10n.classesTitle),
            const SizedBox(height: AppSpacing.s8),
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                for (final tab in data.tabs)
                  ChoiceChip(
                    label: Text(tab.label),
                    selected: tab.tab == data.tab,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => onSelectTab(tab.tab),
                  ),
              ],
            ),
          ],
          if (selected != null) ...[
            const SizedBox(height: AppSpacing.sectionGap),
            _Heading(
              data.hasSeveralLocations
                  ? l10n.locationsTitleCount(data.locations.length)
                  : l10n.locationsTitle,
            ),
            const SizedBox(height: AppSpacing.s12),
            if (data.hasSeveralLocations) ...[
              AppSelectorField(
                label: l10n.locationLabel,
                value: selected.selectorValue,
                semanticLabel: selected.selectorSemanticLabel,
                onTap: onChooseLocation,
              ),
              const SizedBox(height: AppSpacing.s12),
            ],
            _LocationCard(card: selected.card, onOpenCenter: onOpenCenter),
            const SizedBox(height: AppSpacing.sectionGap),
            _Heading(l10n.scheduleTitle),
            const SizedBox(height: AppSpacing.s12),
            for (var i = 0; i < selected.offerings.length; i++) ...[
              if (i > 0) const SizedBox(height: 20),
              _OfferingView(block: selected.offerings[i]),
            ],
            if (selected.lastVerifiedLabel != null) ...[
              const SizedBox(height: AppSpacing.s12),
              AppVerifiedLine(label: selected.lastVerifiedLabel!),
            ],
          ] else if (unavailable != null) ...[
            // The location that was asked for is gone: say so, show nothing
            // from another location, and let the student choose (never chosen
            // for them).
            const SizedBox(height: AppSpacing.sectionGap),
            _Heading(
              data.hasSeveralLocations
                  ? l10n.locationsTitleCount(data.locations.length)
                  : l10n.locationsTitle,
            ),
            const SizedBox(height: AppSpacing.s12),
            AppSelectorField(
              label: l10n.locationLabel,
              value: unavailable.placeholder,
              semanticLabel: unavailable.selectorSemanticLabel,
              isPlaceholder: true,
              onTap: onChooseLocation,
            ),
            const SizedBox(height: AppSpacing.s12),
            AppStateView(
              compact: true,
              icon: Icons.location_off_outlined,
              title: unavailable.notice,
              actionLabel: unavailable.placeholder,
              onAction: onChooseLocation,
            ),
          ],
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: context.appText.titleLarge),
  );
}

/// A titled line of the About section.
class _Fact extends StatelessWidget {
  const _Fact(this.title, this.text);

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.s12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.appText.labelLarge),
        const SizedBox(height: AppSpacing.s4),
        Text(text, style: context.appText.bodyMedium),
      ],
    ),
  );
}

IconData _linkIcon(TeacherLinkKind kind) => switch (kind) {
  TeacherLinkKind.lms => Icons.school_outlined,
  TeacherLinkKind.website => Icons.language,
  TeacherLinkKind.whatsapp => Icons.chat_outlined,
  TeacherLinkKind.youtube ||
  TeacherLinkKind.tiktok => Icons.play_circle_outline,
  TeacherLinkKind.facebook || TeacherLinkKind.instagram => Icons.people_outline,
  TeacherLinkKind.other => Icons.link,
};

/// An external link: what it is, where it goes, and that it leaves the app.
class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.link, required this.onTap});

  final ProfileLink link;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    label: link.semanticLabel,
    excludeSemantics: true,
    onTap: onTap,
    child: ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(_linkIcon(link.kind)),
      title: Text(link.label),
      subtitle: Text(link.host),
      trailing: const Icon(Icons.open_in_new, size: 20),
      onTap: onTap,
    ),
  );
}

class _PlatformCard extends StatelessWidget {
  const _PlatformCard({required this.link, required this.onTap});

  final ProfileLink link;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Heading(l10n.learningPlatformTitle),
            const SizedBox(height: AppSpacing.s8),
            Text(link.label, style: context.appText.labelLarge),
            const SizedBox(height: AppSpacing.s4),
            Text(
              l10n.learningPlatformBody,
              style: context.appText.bodyMedium.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(link.host, style: context.appText.caption),
            const SizedBox(height: AppSpacing.s12),
            OutlinedButton.icon(
              onPressed: onTap,
              icon: const Icon(Icons.open_in_new, size: 20),
              label: Text(l10n.visitLearningPlatform),
            ),
          ],
        ),
      ),
    );
  }
}

/// The photo, 2:1 at the full content width with radius 12 (S07 §4.2). Until
/// portraits are authorized (D6) it is the neutral placeholder; the layout is
/// the same either way.
class _Hero extends StatelessWidget {
  const _Hero({required this.photoA11y, required this.name, this.photoUrl});

  /// The portrait's web address, or null.
  final String? photoUrl;

  final String photoA11y;

  /// The teacher's name, which the illustrated portrait is drawn from.
  final String name;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: photoA11y,
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.medium),
        child: AspectRatio(
          aspectRatio: 2,
          child: AppPhoto(
            url: photoUrl,
            alignment: AppPhoto.portraitAlignment,
            placeholder: AppPhotoPlaceholder(
              icon: Icons.person_outline,
              iconSize: 48,
              seed: name,
            ),
          ),
        ),
      ),
    );
  }
}

/// "Omar Nabil [Demo]" and "Physics • Secondary 2 & 3" (S07 §4.3).
class _NameAndSubtitle extends StatelessWidget {
  const _NameAndSubtitle({required this.data});

  final TeacherProfileData data;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final grades = data.gradesLabel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.s8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              header: true,
              child: Text(data.name, style: context.appText.display),
            ),
            if (data.isDemo) AppDemoBadge(label: l10n.demoChip),
          ],
        ),
        if (data.verifiedLabel != null || data.modeLabels.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s8),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s4,
            children: [
              if (data.verifiedLabel != null)
                _Pill(data.verifiedLabel!, icon: Icons.verified_outlined),
              for (final mode in data.modeLabels) _Pill(mode),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.s4),
        Text.rich(
          TextSpan(
            style: context.appText.bodyLarge.copyWith(
              color: colors.textPrimary,
            ),
            children: [
              TextSpan(
                text: data.subjectLabel,
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
              if (grades != null) TextSpan(text: ' • $grades'),
            ],
          ),
        ),
      ],
    );
  }
}

/// A small labelled indicator under the name.
class _Pill extends StatelessWidget {
  const _Pill(this.text, {this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadii.medium),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s8,
          vertical: AppSpacing.s4,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: colors.success),
              const SizedBox(width: AppSpacing.s4),
            ],
            Flexible(
              child: Text(
                text,
                style: context.appText.bodyMedium.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The location card (S07 §4.5): the selected location only. A branch opens the
/// center profile on that branch.
class _LocationCard extends StatelessWidget {
  const _LocationCard({required this.card, required this.onOpenCenter});

  final LocationCardData card;
  final ValueChanged<String> onOpenCenter;

  static IconData _icon(LocationRowKind kind) => switch (kind) {
    LocationRowKind.branch => Icons.location_on_outlined,
    LocationRowKind.address => Icons.map_outlined,
    LocationRowKind.inPerson => Icons.groups_outlined,
    LocationRowKind.online => Icons.wifi,
  };

  @override
  Widget build(BuildContext context) {
    final route = card.centerRoute;
    return AppLocationCard(
      icon: card.isOnline
          ? Icons.laptop_outlined
          : Icons.account_balance_outlined,
      title: card.title,
      details: [
        for (final row in card.rows)
          AppInfoRow(icon: _icon(row.kind), text: row.text),
      ],
      semanticLabel: card.openCenterA11y,
      onTap: route == null ? null : () => onOpenCenter(route),
    );
  }
}

/// One offering at the location: its heading (when there are several), its
/// schedule rows and its own price (S07 §4.6, §4.7, T-4, T-5).
class _OfferingView extends StatelessWidget {
  const _OfferingView({required this.block});

  final OfferingBlock block;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final heading = block.heading;
    final price = block.price;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (block.title != null) ...[
          Text(block.title!, style: context.appText.titleLarge),
          const SizedBox(height: AppSpacing.s4),
        ],
        if (heading != null) ...[
          Text(heading, style: context.appText.labelLarge),
          const SizedBox(height: AppSpacing.s4),
        ],
        if (block.facts != null) ...[
          Text(block.facts!, style: context.appText.bodyMedium),
          const SizedBox(height: AppSpacing.s8),
        ],
        for (final line in [block.description, block.platformLine])
          if (line != null) ...[
            Text(line, style: context.appText.bodyMedium),
            const SizedBox(height: AppSpacing.s8),
          ],
        if (block.classification != null) ...[
          Text(
            block.classification!,
            style: context.appText.bodyMedium.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
          if (block.fitNote != null)
            Text(
              block.fitNote!,
              style: context.appText.caption.copyWith(
                color: block.fits
                    ? context.appColors.success
                    : context.appColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          const SizedBox(height: AppSpacing.s8),
        ],
        if (!block.hasSchedule)
          AppStateView(
            compact: true,
            icon: Icons.event_busy_outlined,
            title: l10n.noScheduleTitle,
            message: l10n.noScheduleBody,
          )
        else ...[
          AppScheduleList(rows: block.slots),
          const SizedBox(height: AppSpacing.s12),
          if (price != null)
            AppPriceBanner(
              amount: price.amount,
              unit: price.unit,
              semanticLabel: price.bannerSemanticLabel,
            )
          else
            AppPriceUnavailable(label: l10n.priceUnavailable),
        ],
      ],
    );
  }
}

/// Skeletons while the profile loads (S07 §7): photo, name, subtitle, About
/// lines, the location card and the schedule.
class ProfileSkeleton extends StatelessWidget {
  const ProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: AppSpacing.s4),
        AspectRatio(
          aspectRatio: 2,
          child: AppSkeleton(height: double.infinity, radius: AppRadii.medium),
        ),
        SizedBox(height: AppSpacing.s16),
        AppSkeleton(width: 220, height: 32),
        SizedBox(height: AppSpacing.s8),
        AppSkeleton(width: 180, height: 20),
        SizedBox(height: AppSpacing.sectionGap),
        AppSkeleton(width: 80, height: 24),
        SizedBox(height: AppSpacing.s8),
        AppSkeleton(height: 16),
        SizedBox(height: AppSpacing.s8),
        AppSkeleton(height: 16),
        SizedBox(height: AppSpacing.s8),
        AppSkeleton(width: 240, height: 16),
        SizedBox(height: AppSpacing.sectionGap),
        AppSkeleton(height: 96, radius: AppRadii.medium),
        SizedBox(height: AppSpacing.sectionGap),
        AppSkeleton(height: 44, radius: AppRadii.medium),
        SizedBox(height: AppSpacing.s8),
        AppSkeleton(height: 44, radius: AppRadii.medium),
      ],
    );
  }
}
