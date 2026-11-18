import 'package:flutter/material.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_action_bar.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_chips.dart';
import 'package:thanawia/design_system/widgets/app_listing_cards.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_price.dart';
import 'package:thanawia/design_system/widgets/app_rows.dart';
import 'package:thanawia/design_system/widgets/app_search_field.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';
import 'package:thanawia/design_system/widgets/app_sheet.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_subject.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/design_system/widgets/app_text_field.dart';

// Every shared component in its main states, used by the overflow and
// accessibility tests at all 9 width × text-size combinations, and to render
// review screenshots. Test-only: the app has no component gallery (a gallery
// never replaces the screen gates).

/// The gallery inside a themed app.
Widget componentGalleryApp({bool includeDisabled = true}) => MaterialApp(
  theme: AppTheme.light(),
  debugShowCheckedModeBanner: false,
  home: Scaffold(body: ComponentGallery(includeDisabled: includeDisabled)),
);

/// Two Home grid cards side by side with equal heights; on small phones or at
/// large text they become one column (S04 §7), as the Home screen will do.
class _GridCardsRow extends StatelessWidget {
  const _GridCardsRow();

  static void _noop() {}

  static Widget _omar({required bool fill}) => AppTeacherGridCard(
    name: 'Omar Nabil',
    subject: 'Physics',
    areaLabel: 'Shoubra, Cairo',
    price: const AppPriceValue(
      amount: 'EGP 200',
      unit: '/ session',
      semanticLabel: '200 Egyptian pounds per session',
    ),
    demoLabel: 'Demo',
    semanticLabel:
        'Omar Nabil, Physics, Shoubra, Cairo, 200 Egyptian pounds per '
        'session. Demo listing.',
    fillHeight: fill,
    onTap: _noop,
  );

  static Widget _mariam({required bool fill}) => AppTeacherGridCard(
    name: 'Mariam Adel',
    subject: 'English',
    areaLabel: 'Shoubra, Cairo',
    price: const AppPriceValue(
      amount: 'From EGP 200',
      unit: '/ session',
      semanticLabel: 'from 200 Egyptian pounds per session',
    ),
    demoLabel: 'Demo',
    semanticLabel:
        'Mariam Adel, English, Shoubra, Cairo, from 200 Egyptian pounds per '
        'session. Demo listing.',
    fillHeight: fill,
    onTap: _noop,
  );

  @override
  Widget build(BuildContext context) {
    final narrow =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    if (narrow) {
      return Column(
        children: [
          _omar(fill: false),
          const SizedBox(height: AppSpacing.s12),
          _mariam(fill: false),
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _omar(fill: true)),
          const SizedBox(width: AppSpacing.s16),
          Expanded(child: _mariam(fill: true)),
        ],
      ),
    );
  }
}

class ComponentGallery extends StatefulWidget {
  const ComponentGallery({this.includeDisabled = true, super.key});

  /// Disabled controls are exempt from contrast rules; the contrast test
  /// leaves them out.
  final bool includeDisabled;

  @override
  State<ComponentGallery> createState() => _ComponentGalleryState();
}

class _ComponentGalleryState extends State<ComponentGallery> {
  final _search = TextEditingController(text: 'Physics');
  String _tab = 'teachers';
  final _subjects = <String>{'Physics'};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _noop() {}

  @override
  Widget build(BuildContext context) {
    final disabled = widget.includeDisabled;
    const gap = SizedBox(height: AppSpacing.s12);
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.pageMargin),
        children: [
          const AppSectionHeader(title: 'Buttons'),
          gap,
          AppPrimaryButton(
            label: 'Contact teacher',
            icon: Icons.sms_outlined,
            onPressed: _noop,
            expand: true,
          ),
          gap,
          AppPrimaryButton(label: 'Log in', onPressed: _noop, loading: true),
          gap,
          AppSecondaryButton(
            label: 'Directions',
            icon: Icons.near_me_outlined,
            onPressed: _noop,
            expand: true,
          ),
          if (disabled) ...[
            gap,
            const AppPrimaryButton(label: 'Contact center', onPressed: null),
          ],
          gap,
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppFilterButton(
                label: 'Filter · 2',
                semanticLabel: 'Filter, 2 active',
                onTap: _noop,
              ),
              AppTonalButton(
                label: 'Try again',
                icon: Icons.refresh,
                onPressed: _noop,
              ),
              AppSortButton(
                label: 'Sort: Most relevant',
                semanticLabel: 'Sort: Most relevant. Change sort order',
                onTap: _noop,
              ),
              AppTextLink(
                label: 'See all',
                semanticLabel: 'See all teachers',
                onPressed: _noop,
              ),
              AppIconButton(
                icon: Icons.arrow_back,
                semanticLabel: 'Back',
                onPressed: _noop,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s24),
          const AppSectionHeader(title: 'Inputs'),
          gap,
          AppSearchField(
            hintText: 'Teacher, subject, or center',
            shortHintText: 'Search',
            semanticLabel: 'Search teachers, subjects, or centers',
            onTap: _noop,
          ),
          gap,
          AppSearchField(
            hintText: 'Teacher, subject, or center',
            shortHintText: 'Search',
            semanticLabel: 'Search teachers, subjects, or centers',
            controller: _search,
            clearLabel: 'Clear search',
          ),
          gap,
          const AppTextField(
            label: 'Email',
            icon: Icons.mail_outline,
            hintText: 'name@example.com',
          ),
          gap,
          const AppTextField(
            label: 'Password',
            icon: Icons.lock_outline,
            obscurable: true,
            showPasswordLabel: 'Show password',
            hidePasswordLabel: 'Hide password',
            errorText: 'Use at least 8 characters.',
          ),
          if (disabled) ...[
            gap,
            const AppTextField(label: 'Grade', enabled: false),
          ],
          const SizedBox(height: AppSpacing.s24),
          const AppSectionHeader(title: 'Selectors'),
          gap,
          AppSegmentedControl<String>(
            segments: const [
              AppSegment(value: 'teachers', label: 'Teachers'),
              AppSegment(value: 'centers', label: 'Centers'),
            ],
            selected: _tab,
            onChanged: (value) => setState(() => _tab = value),
            semanticLabelBuilder: (label, position, count) =>
                '$label, tab, $position of $count',
          ),
          gap,
          Wrap(
            spacing: AppSpacing.s8,
            children: [
              for (final subject in const [
                'Physics',
                'Chemistry',
                'Math',
                'English',
              ])
                AppChoiceChip(
                  label: subject,
                  selected: _subjects.contains(subject),
                  onTap: () => setState(() {
                    if (!_subjects.remove(subject)) _subjects.add(subject);
                  }),
                ),
              if (disabled)
                const AppChoiceChip(
                  label: 'Biology',
                  selected: false,
                  onTap: null,
                ),
            ],
          ),
          Wrap(
            spacing: AppSpacing.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppActiveFilterChip(
                label: 'Physics',
                removeSemanticLabel: 'Remove filter: Physics',
                onRemove: _noop,
              ),
              AppActiveFilterChip(
                label: 'All areas',
                removeSemanticLabel: 'Remove filter: All areas',
                onRemove: _noop,
              ),
              AppTextLink(label: 'Reset', onPressed: _noop),
            ],
          ),
          gap,
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (glyph, label) in const [
                  (AppSubjectGlyph.physics, 'Physics'),
                  (AppSubjectGlyph.chemistry, 'Chemistry'),
                  (AppSubjectGlyph.math, 'Math'),
                  (AppSubjectGlyph.english, 'English'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.s8),
                    child: AppSubjectTile(
                      glyph: glyph,
                      label: label,
                      onTap: _noop,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s24),
          AppSectionHeader(
            title: 'Cards and rows',
            actionLabel: 'See all',
            actionSemanticLabel: 'See all cards',
            onAction: _noop,
          ),
          gap,
          AppCard(
            onTap: _noop,
            semanticLabel:
                'Omar Nabil, Physics, Shoubra, Cairo and 1 more, In-person '
                'and Online, 200 Egyptian pounds per session. Demo listing.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpacing.s8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Omar Nabil',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const AppDemoBadge(label: 'Demo'),
                  ],
                ),
                const SizedBox(height: AppSpacing.s4),
                const AppInfoRow(
                  icon: Icons.location_on_outlined,
                  text: 'Shoubra, Cairo · +1 more',
                ),
                const AppInfoRow(
                  icon: Icons.laptop_outlined,
                  text: 'In-person & Online',
                ),
                const SizedBox(height: AppSpacing.s4),
                const AppPriceTag(
                  amount: 'EGP 200',
                  unit: '/ session',
                  semanticLabel: '200 Egyptian pounds per session',
                ),
              ],
            ),
          ),
          gap,
          AppLocationCard(
            icon: Icons.account_balance_outlined,
            title: 'Horizon Learning Center',
            details: const [
              AppInfoRow(
                icon: Icons.location_on_outlined,
                text: 'Shoubra branch',
              ),
              AppInfoRow(
                icon: Icons.map_outlined,
                text: 'Demo address · Shoubra, Cairo',
              ),
              AppInfoRow(
                icon: Icons.groups_outlined,
                text: 'In-person classes',
              ),
            ],
            onTap: _noop,
            semanticLabel: 'Open Horizon Learning Center, Shoubra branch',
          ),
          gap,
          const AppScheduleList(
            rows: ['Sunday · 6:00–8:00 PM', 'Tuesday · 5:00–7:00 PM'],
          ),
          gap,
          const AppPriceBanner(
            amount: 'EGP 200',
            unit: '/ session',
            semanticLabel: 'Price: 200 Egyptian pounds per session',
          ),
          gap,
          const AppScheduleTile(
            title: 'Sunday · 6:00–8:00 PM',
            subtitle: 'Physics · Omar Nabil',
          ),
          gap,
          const Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              AppDemoBadge(label: 'Demo'),
              AppStatusBadge(label: '2 branches', tone: AppBadgeTone.info),
              AppStatusBadge(label: 'In stock', tone: AppBadgeTone.success),
              AppStatusBadge(label: 'Out of stock'),
            ],
          ),
          const SizedBox(height: AppSpacing.s24),
          const AppSectionHeader(title: 'Teacher and center cards'),
          gap,
          const _GridCardsRow(),
          gap,
          AppTeacherListCard(
            name: 'Ahmed Hossam',
            subject: 'Math',
            areaLabel: 'Shoubra, Cairo · +1 more',
            modeLabel: 'In-person & Online',
            price: const AppPriceValue(
              amount: 'EGP 250',
              unit: '/ session',
              semanticLabel: '250 Egyptian pounds per session',
            ),
            demoLabel: 'Demo',
            semanticLabel:
                'Ahmed Hossam, Math, Shoubra, Cairo and 1 more, In-person '
                'and Online, 250 Egyptian pounds per session. Demo listing.',
            onTap: _noop,
          ),
          gap,
          AppTeacherListCard(
            name: 'Omar Nabil',
            subject: 'Physics',
            onlineLabel: 'Online',
            price: const AppPriceValue(
              amount: 'EGP 200',
              unit: '/ session',
              semanticLabel: '200 Egyptian pounds per session',
            ),
            demoLabel: 'Demo',
            semanticLabel:
                'Omar Nabil, Physics, Online, 200 Egyptian pounds per '
                'session. Demo listing.',
            onTap: _noop,
          ),
          gap,
          AppTeacherRowCard(
            name: 'Mariam Adel',
            subject: 'English',
            price: const AppPriceValue(
              amount: 'From EGP 200',
              unit: '/ session',
              semanticLabel: 'from 200 Egyptian pounds per session',
            ),
            demoLabel: 'Demo',
            semanticLabel:
                'Mariam Adel, English, from 200 Egyptian pounds per '
                'session. Demo listing.',
            onTap: _noop,
          ),
          gap,
          AppCenterCoverCard(
            name: 'Horizon Learning Center',
            branchLine: 'Shoubra branch · 2 branches',
            demoLabel: 'Demo',
            semanticLabel:
                'Horizon Learning Center, Shoubra branch, 2 branches. '
                'Demo listing.',
            onTap: _noop,
          ),
          gap,
          AppCenterListCard(
            name: 'Horizon Learning Center',
            areaLabel: 'Shoubra, Cairo · +1 more',
            branchCountLabel: '2 branches',
            subjectsLine: 'Physics · Math · English',
            demoLabel: 'Demo',
            semanticLabel:
                'Horizon Learning Center, Shoubra, Cairo and 1 more, 2 '
                'branches, Physics · Math · English. Demo listing.',
            onTap: _noop,
          ),
          gap,
          const AppLoadingRegion(
            semanticLabel: 'Loading teachers',
            child: Column(
              children: [
                AppListCardSkeleton(),
                SizedBox(height: AppSpacing.s12),
                AppCoverCardSkeleton(),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s24),
          const AppSectionHeader(title: 'Branch and location selectors'),
          gap,
          AppSelectorField(
            label: 'Branch',
            value: 'Shoubra branch',
            semanticLabel: 'Branch: Shoubra branch. Double-tap to change.',
            onTap: _noop,
          ),
          gap,
          AppSelectorField(
            label: 'Location',
            value: 'Shoubra branch · Horizon Learning Center',
            semanticLabel:
                'Location: Horizon Learning Center, Shoubra branch. '
                'Double-tap to change.',
            onTap: _noop,
          ),
          gap,
          AppSelectorField(
            label: 'Branch',
            value: 'Choose a branch',
            isPlaceholder: true,
            semanticLabel:
                'Branch: none selected. Double-tap to choose a branch.',
            onTap: _noop,
          ),
          gap,
          const AppSelectorField(
            label: 'Branch',
            value: 'Shoubra branch',
            semanticLabel: 'Branch: Shoubra branch',
          ),
          const SizedBox(height: AppSpacing.s24),
          const AppSectionHeader(title: 'Feedback'),
          gap,
          const AppMessageBanner(
            message: "You're offline. Showing results saved on this device.",
          ),
          gap,
          const AppMessageBanner(
            message: 'Schedule may be outdated.',
            tone: AppBannerTone.warning,
          ),
          gap,
          const AppMessageBanner(
            message: "Couldn't refresh. Showing earlier results.",
            tone: AppBannerTone.error,
          ),
          gap,
          AppStateView(
            compact: true,
            icon: Icons.person_search_outlined,
            title: 'No teachers listed in Shoubra yet',
            message:
                "We're adding verified teachers. Try another area or "
                'explore all teachers.',
            actionLabel: 'Explore all teachers',
            actionStyle: AppStateActionStyle.text,
            onAction: _noop,
          ),
          gap,
          AppStateView(
            icon: Icons.error_outline,
            tone: AppStateTone.error,
            title: 'Something went wrong',
            message: "We couldn't load this profile. Please try again.",
            actionLabel: 'Try again',
            actionStyle: AppStateActionStyle.primary,
            onAction: _noop,
          ),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSkeleton(height: 112, radius: 12),
              SizedBox(height: AppSpacing.s8),
              AppSkeleton(width: 160),
            ],
          ),
          gap,
          const SizedBox(
            height: 48,
            child: AppLoadingIndicator(semanticLabel: 'Loading teachers'),
          ),
          const SizedBox(height: AppSpacing.s24),
          const AppSectionHeader(title: 'Sheet and action bar'),
          gap,
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: AppSheet(
              title: 'Sort by',
              closeLabel: 'Close sort options',
              body: Column(
                children: [
                  AppSheetOption(
                    label: 'Most relevant',
                    selected: true,
                    onTap: _noop,
                  ),
                  const Divider(),
                  AppSheetOption(
                    label: 'Ain Shams branch',
                    subtitle: 'Ain Shams, Cairo',
                    icon: Icons.account_balance_outlined,
                    selected: false,
                    onTap: _noop,
                  ),
                ],
              ),
            ),
          ),
          gap,
          AppActionBar(
            note: 'Demo listing: contact and directions are disabled.',
            primary: AppBarAction(
              label: 'Contact teacher',
              icon: Icons.sms_outlined,
              onPressed: disabled ? null : _noop,
            ),
            secondary: AppBarAction(
              label: 'Directions',
              icon: Icons.near_me_outlined,
              onPressed: disabled ? null : _noop,
            ),
          ),
        ],
      ),
    );
  }
}
