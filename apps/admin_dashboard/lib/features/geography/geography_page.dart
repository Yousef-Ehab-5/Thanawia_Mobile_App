import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia_admin_dashboard/data/geography.dart';
import 'package:thanawia_admin_dashboard/features/geography/geography_forms.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

enum _Show { all, active, inactive }

/// Geography: Country -> Governorate -> Area. Platform owners add governorates
/// and areas, rename them (English and Arabic), turn them on and off, set the
/// display order and coordinates. Every application reads the list from the
/// database, so a new area is offered to students and centers within minutes.
/// Nothing that people or branches use can be deleted: it is turned off, and
/// the records that use it keep it.
class GeographyPage extends ConsumerStatefulWidget {
  const GeographyPage({super.key});

  @override
  ConsumerState<GeographyPage> createState() => _GeographyPageState();
}

class _GeographyPageState extends ConsumerState<GeographyPage> {
  final _search = TextEditingController();
  String? _governorate;
  _Show _show = _Show.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final geography = ref.watch(geographyProvider);
    final owner = ref.watch(identityProvider).isOwner;
    final busy = ref.watch(adminActionsProvider);
    return PageBody(
      children: [
        const AppMessageBanner(
          message:
              'Places are shared by every application: students choose their '
              'area, centers place their branches, and discovery filters by '
              'area. A new or renamed place reaches the apps within a few '
              'minutes, with no app update. Turning a place off stops new '
              'choices of it; students, branches and classes that already use '
              'it keep it. A place that is in use is never deleted.',
          tone: AppBannerTone.info,
        ),
        if (!owner) ...[
          const SizedBox(height: AppSpacing.s8),
          const OwnerOnlyNote(
            'Read only: geography changes are for platform owners.',
          ),
        ],
        const SizedBox(height: AppSpacing.s16),
        ...inlineAsync(
          value: geography,
          what: 'the geography',
          builder: (g) => [
            _Toolbar(
              geography: g,
              search: _search,
              governorate: _governorate,
              show: _show,
              owner: owner,
              busy: busy,
              onChanged: () => setState(() {}),
              onGovernorate: (v) => setState(() => _governorate = v),
              onShow: (v) => setState(() => _show = v),
            ),
            const SizedBox(height: AppSpacing.s16),
            ..._sections(g, owner, busy),
          ],
        ),
      ],
    );
  }

  List<Widget> _sections(Geography g, bool owner, bool busy) {
    if (g.areas.isEmpty && g.governorates.isEmpty) {
      return const [
        EmptyNote(
          icon: Icons.public_outlined,
          title: 'No places yet',
          message: 'Add a governorate, then its areas.',
        ),
      ];
    }
    final out = <Widget>[];
    var anyArea = false;
    for (final gov in g.governorates) {
      if (_governorate != null && gov.id != _governorate) continue;
      final areas = [
        for (final a in g.areasOf(gov.id))
          if (a.matches(_search.text, gov) &&
              (_show == _Show.all ||
                  (_show == _Show.active && a.active) ||
                  (_show == _Show.inactive && !a.active)))
            a,
      ];
      final searching = _search.text.trim().isNotEmpty || _show != _Show.all;
      if (areas.isEmpty && searching) continue;
      anyArea = anyArea || areas.isNotEmpty;
      if (out.isNotEmpty) {
        out.add(
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.s16),
            child: Divider(height: 1),
          ),
        );
      }
      out
        ..add(_GovernorateHeader(gov: gov, owner: owner, busy: busy))
        ..addAll([
          if (areas.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.s12),
              child: EmptyNote(
                icon: Icons.location_off_outlined,
                title: 'No areas in this governorate yet',
              ),
            ),
          for (final a in areas)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s4),
              child: _AreaRow(area: a, gov: gov, owner: owner, busy: busy),
            ),
        ]);
    }
    if (!anyArea && out.isEmpty) {
      out.add(
        const EmptyNote(
          icon: Icons.search_off,
          title: 'No place matches',
          message: 'Try another spelling, in English or Arabic.',
        ),
      );
    }
    return out;
  }
}

class _Toolbar extends ConsumerWidget {
  const _Toolbar({
    required this.geography,
    required this.search,
    required this.governorate,
    required this.show,
    required this.owner,
    required this.busy,
    required this.onChanged,
    required this.onGovernorate,
    required this.onShow,
  });

  final Geography geography;
  final TextEditingController search;
  final String? governorate;
  final _Show show;
  final bool owner;
  final bool busy;
  final VoidCallback onChanged;
  final ValueChanged<String?> onGovernorate;
  final ValueChanged<_Show> onShow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = geography.areas.where((a) => a.active).length;
    return Wrap(
      spacing: AppSpacing.s12,
      runSpacing: AppSpacing.s12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 320,
          child: TextField(
            controller: search,
            onChanged: (_) => onChanged(),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: 'Search places',
              hintText: 'English or Arabic',
              suffixIcon: search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        search.clear();
                        onChanged();
                      },
                    ),
            ),
          ),
        ),
        SizedBox(
          width: 220,
          child: DropdownButtonFormField<String?>(
            initialValue: governorate,
            decoration: const InputDecoration(labelText: 'Governorate'),
            items: [
              const DropdownMenuItem(value: null, child: Text('All')),
              for (final gov in geography.governorates)
                DropdownMenuItem(value: gov.id, child: Text(gov.name)),
            ],
            onChanged: onGovernorate,
          ),
        ),
        SegmentedButton<_Show>(
          segments: [
            const ButtonSegment(value: _Show.all, label: Text('All')),
            ButtonSegment(value: _Show.active, label: Text('On ($active)')),
            ButtonSegment(
              value: _Show.inactive,
              label: Text('Off (${geography.areas.length - active})'),
            ),
          ],
          selected: {show},
          onSelectionChanged: (s) => onShow(s.first),
        ),
        if (owner) ...[
          OutlinedButton.icon(
            icon: const Icon(Icons.add_location_alt_outlined),
            label: const Text('Add governorate'),
            onPressed: busy
                ? null
                : () => unawaited(showGovernorateForm(context, ref, null)),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Add area'),
            onPressed: busy || geography.governorates.isEmpty
                ? null
                : () => unawaited(
                    showAreaForm(
                      context,
                      geography,
                      null,
                      preferGovernorate: governorate,
                    ),
                  ),
          ),
        ],
      ],
    );
  }
}

class _GovernorateHeader extends ConsumerWidget {
  const _GovernorateHeader({
    required this.gov,
    required this.owner,
    required this.busy,
  });

  final GeoGovernorate gov;
  final bool owner;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(adminActionsProvider.notifier);
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.s8,
        bottom: AppSpacing.s16,
      ),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: AppSpacing.s12,
              runSpacing: AppSpacing.s8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Semantics(
                  header: true,
                  child: Text(gov.name, style: context.appText.titleLarge),
                ),
                if (gov.nameAr != null)
                  Directionality(
                    textDirection: TextDirection.rtl,
                    child: Text(
                      gov.nameAr!,
                      style: context.appText.titleMedium.copyWith(
                        color: context.appColors.textSecondary,
                      ),
                    ),
                  ),
                StatusPill(
                  gov.active ? 'On' : 'Off',
                  tone: gov.active ? PillTone.good : PillTone.neutral,
                ),
                // On its own line, under the name.
                SizedBox(
                  width: double.infinity,
                  child: Text(
                    '${gov.areasActive} of ${gov.areas} areas on · '
                    '${gov.centers} centers · ${gov.students} students',
                    style: context.appText.bodyMedium.copyWith(
                      color: context.appColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (owner)
            Wrap(
              children: [
                IconButton(
                  tooltip: 'Edit ${gov.name}',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: busy
                      ? null
                      : () => unawaited(showGovernorateForm(context, ref, gov)),
                ),
                Semantics(
                  label: '${gov.name}: ${gov.active ? 'on' : 'off'}',
                  child: Switch(
                    value: gov.active,
                    onChanged: busy
                        ? null
                        : (v) => unawaited(
                            _toggle(
                              context,
                              actions,
                              'governorate',
                              gov.id,
                              gov.name,
                              v,
                              'Its ${gov.areas} areas stay valid for people '
                                  'who already use them, but none can be chosen '
                                  'for anything new while it is off.',
                            ),
                          ),
                  ),
                ),
                if (gov.deletable)
                  IconButton(
                    tooltip: 'Delete ${gov.name} (it has no areas)',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: busy
                        ? null
                        : () => unawaited(
                            _delete(
                              context,
                              actions,
                              'governorate',
                              gov.id,
                              gov.name,
                            ),
                          ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _AreaRow extends ConsumerWidget {
  const _AreaRow({
    required this.area,
    required this.gov,
    required this.owner,
    required this.busy,
  });

  final GeoArea area;
  final GeoGovernorate gov;
  final bool owner;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(adminActionsProvider.notifier);
    final where = area.latitude == null
        ? null
        : '${area.latitude!.toStringAsFixed(4)}, '
              '${area.longitude!.toStringAsFixed(4)}';
    return ListRow(
      title: area.nameAr == null ? area.name : '${area.name} · ${area.nameAr}',
      pills: [
        StatusPill(
          area.active ? 'On' : 'Off',
          tone: area.active ? PillTone.good : PillTone.neutral,
        ),
        if (area.inUse) const StatusPill('In use', tone: PillTone.info),
      ],
      subtitle: [
        '${area.centers} ${area.centers == 1 ? 'center' : 'centers'}, ${area.centersListed} listed',
        '${area.branches} ${area.branches == 1 ? 'branch' : 'branches'}',
        '${area.teachers} ${area.teachers == 1 ? 'teacher' : 'teachers'}',
        '${area.students} ${area.students == 1 ? 'student' : 'students'}',
        'order ${area.sortOrder}',
        ?where,
        'id ${area.id}',
      ].join(' · '),
      trailing: owner
          ? Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.s8,
              children: [
                IconButton(
                  tooltip: 'Edit ${area.name}',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: busy
                      ? null
                      : () => unawaited(
                          showAreaForm(
                            context,
                            ref.read(geographyProvider).requireValue,
                            area,
                          ),
                        ),
                ),
                Semantics(
                  label: '${area.name}: ${area.active ? 'on' : 'off'}',
                  child: Switch(
                    value: area.active,
                    onChanged: busy
                        ? null
                        : (v) => unawaited(
                            _toggle(
                              context,
                              actions,
                              'area',
                              area.id,
                              area.name,
                              v,
                              area.inUse
                                  ? '${area.branches} branches and '
                                        '${area.students} students use it: '
                                        'they keep it.'
                                  : 'Nobody uses it yet.',
                            ),
                          ),
                  ),
                ),
                if (!area.inUse)
                  IconButton(
                    tooltip: 'Delete ${area.name} (nothing uses it)',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: busy
                        ? null
                        : () => unawaited(
                            _delete(
                              context,
                              actions,
                              'area',
                              area.id,
                              area.name,
                            ),
                          ),
                  ),
              ],
            )
          : null,
    );
  }
}

Future<void> _toggle(
  BuildContext context,
  AdminActions actions,
  String kind,
  String id,
  String name,
  bool on,
  String consequence,
) async {
  if (on) {
    await runAndShow(context, actions.setGeoActive(kind, id, active: true));
    return;
  }
  final reason = await askReason(
    context,
    title: 'Turn off $name?',
    message:
        '$consequence It can be turned on again at any time. The reason goes '
        'into the audit log.',
    confirmLabel: 'Turn off',
  );
  if (reason == null || !context.mounted) return;
  await runAndShow(
    context,
    actions.setGeoActive(kind, id, active: false, reason: reason),
  );
}

Future<void> _delete(
  BuildContext context,
  AdminActions actions,
  String kind,
  String id,
  String name,
) async {
  final reason = await askReason(
    context,
    title: 'Delete $name?',
    message:
        'Nothing uses it, so it can be deleted for good. If it is only '
        'unwanted, turn it off instead. The reason goes into the audit log.',
    confirmLabel: 'Delete',
    destructive: true,
  );
  if (reason == null || !context.mounted) return;
  await runAndShow(context, actions.deleteGeo(kind, id, reason));
}
