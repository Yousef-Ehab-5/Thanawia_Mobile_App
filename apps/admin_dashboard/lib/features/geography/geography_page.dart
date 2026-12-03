import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia_admin_dashboard/data/admin_repository.dart';
import 'package:thanawia_admin_dashboard/data/geography.dart';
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
            _AreaRow(area: a, gov: gov, owner: owner, busy: busy),
        ])
        ..add(const SizedBox(height: AppSpacing.s16));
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
                : () => unawaited(_governorateForm(context, ref, null)),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Add area'),
            onPressed: busy || geography.governorates.isEmpty
                ? null
                : () => unawaited(
                    _areaForm(
                      context,
                      ref,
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
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s4,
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
                Text(
                  '${gov.areasActive} of ${gov.areas} areas on · '
                  '${gov.centers} centers · ${gov.students} students',
                  style: context.appText.bodyMedium.copyWith(
                    color: context.appColors.textSecondary,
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
                      : () => unawaited(_governorateForm(context, ref, gov)),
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
                          _areaForm(
                            context,
                            ref,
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

String? _blank(String s) => s.trim().isEmpty ? null : s.trim();

Future<void> _governorateForm(
  BuildContext context,
  WidgetRef ref,
  GeoGovernorate? existing,
) async {
  final values = await askFields(
    context,
    title: existing == null ? 'Add a governorate' : 'Edit ${existing.name}',
    message:
        'Egypt is the supported country. The Arabic name is searched '
        'alongside the English one.',
    fields: [
      FieldSpec('English name', maxLength: 60, initial: existing?.name ?? ''),
      FieldSpec(
        'Arabic name',
        maxLength: 60,
        required: false,
        initial: existing?.nameAr ?? '',
      ),
      FieldSpec(
        'Display order (empty: last)',
        required: false,
        initial: existing?.sortOrder.toString() ?? '',
        hint: 'A whole number',
      ),
    ],
    confirmLabel: existing == null ? 'Add' : 'Save',
  );
  if (values == null || !context.mounted) return;
  await runAndShow(
    context,
    ref
        .read(adminActionsProvider.notifier)
        .saveGovernorate(
          id: existing?.id,
          data: {
            'name': values[0],
            'name_ar': _blank(values[1]),
            'sort_order': _blank(values[2]),
            'country_id': existing?.countryId ?? 'egypt',
          },
        ),
  );
}

Future<void> _areaForm(
  BuildContext context,
  WidgetRef ref,
  Geography geography,
  GeoArea? existing, {
  String? preferGovernorate,
}) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _AreaForm(
      geography: geography,
      existing: existing,
      preferGovernorate: preferGovernorate,
    ),
  );
}

class _AreaForm extends ConsumerStatefulWidget {
  const _AreaForm({
    required this.geography,
    required this.existing,
    required this.preferGovernorate,
  });

  final Geography geography;
  final GeoArea? existing;
  final String? preferGovernorate;

  @override
  ConsumerState<_AreaForm> createState() => _AreaFormState();
}

class _AreaFormState extends ConsumerState<_AreaForm> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _nameAr = TextEditingController(text: widget.existing?.nameAr);
  late final _order = TextEditingController(
    text: widget.existing?.sortOrder.toString(),
  );
  late final _lat = TextEditingController(
    text: widget.existing?.latitude?.toString(),
  );
  late final _lng = TextEditingController(
    text: widget.existing?.longitude?.toString(),
  );
  late String? _gov =
      widget.existing?.governorateId ??
      widget.preferGovernorate ??
      widget.geography.governorates
          .where((g) => g.active)
          .map((g) => g.id)
          .firstOrNull;
  List<SimilarArea> _similar = const [];
  String? _error;
  bool _working = false;

  @override
  void dispose() {
    _name.dispose();
    _nameAr.dispose();
    _order.dispose();
    _lat.dispose();
    _lng.dispose();
    super.dispose();
  }

  Map<String, Object?> get _data => {
    'name': _name.text.trim(),
    'name_ar': _blank(_nameAr.text),
    'governorate_id': _gov,
    'sort_order': _blank(_order.text),
    'latitude': _blank(_lat.text),
    'longitude': _blank(_lng.text),
  };

  /// Looks for the same or a similar place before saving, so the person sees
  /// it (the server refuses an exact duplicate in the same governorate anyway).
  Future<void> _checkSimilar() async {
    final gov = _gov;
    if (gov == null || _name.text.trim().isEmpty) {
      setState(() => _similar = const []);
      return;
    }
    final found = await ref
        .read(adminRepositoryProvider)
        .similarAreas(
          governorateId: gov,
          name: _name.text.trim(),
          nameAr: _blank(_nameAr.text),
          excludeId: widget.existing?.id,
        );
    if (!mounted) return;
    setState(
      () => _similar = switch (found) {
        Ok(:final value) => value,
        _ => const [],
      },
    );
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Enter the English name.');
      return;
    }
    if (_gov == null) {
      setState(() => _error = 'Choose a governorate.');
      return;
    }
    setState(() {
      _working = true;
      _error = null;
    });
    final r = await ref
        .read(adminActionsProvider.notifier)
        .saveArea(id: widget.existing?.id, data: _data);
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop();
      showResult(context, r);
    } else {
      setState(() {
        _working = false;
        _error = r.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    final used = widget.existing?.inUse ?? false;
    final governorates = [
      for (final g in widget.geography.governorates)
        if (g.active || g.id == widget.existing?.governorateId) g,
    ];
    final exact = _similar.any((s) => s.exact && s.sameGovernorate);
    return AlertDialog(
      title: Text(editing ? 'Edit ${widget.existing!.name}' : 'Add an area'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _gov,
                decoration: InputDecoration(
                  labelText: 'Governorate',
                  helperText: used
                      ? 'In use: it keeps its governorate (turn it off '
                            'instead).'
                      : null,
                ),
                items: [
                  for (final g in governorates)
                    DropdownMenuItem(value: g.id, child: Text(g.name)),
                ],
                onChanged: used
                    ? null
                    : (v) {
                        setState(() => _gov = v);
                        unawaited(_checkSimilar());
                      },
              ),
              TextField(
                controller: _name,
                autofocus: true,
                maxLength: 60,
                onChanged: (_) => unawaited(_checkSimilar()),
                decoration: const InputDecoration(labelText: 'English name'),
              ),
              TextField(
                controller: _nameAr,
                maxLength: 60,
                textDirection: TextDirection.rtl,
                onChanged: (_) => unawaited(_checkSimilar()),
                decoration: const InputDecoration(
                  labelText: 'Arabic name (optional)',
                ),
              ),
              if (_similar.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s8),
                AppMessageBanner(
                  message: exact
                      ? 'This place already exists in this governorate: '
                            '${_similar.first.name}'
                            '${_similar.first.nameAr == null ? '' : ' · ${_similar.first.nameAr}'}'
                            '. Edit that one instead.'
                      : 'Similar places exist: '
                            '${[for (final s in _similar.take(4)) '${s.name} (${s.governorate})'].join(', ')}'
                            '. Check that this is not the same place.',
                  tone: exact ? AppBannerTone.error : AppBannerTone.info,
                ),
              ],
              const SizedBox(height: AppSpacing.s8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _lat,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Latitude (optional)',
                        hintText: 'for example 30.0809',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: TextField(
                      controller: _lng,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Longitude (optional)',
                        hintText: 'for example 31.2433',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s12),
              TextField(
                controller: _order,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Display order (empty: last)',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.s8),
                Text(
                  _error!,
                  style: context.appText.bodyMedium.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _working ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _working || exact ? null : () => unawaited(_save()),
          child: Text(editing ? 'Save' : 'Add the area'),
        ),
      ],
    );
  }
}
