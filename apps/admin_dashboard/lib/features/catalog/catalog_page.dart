import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_subject.dart';

import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

final _kindProvider = NotifierProvider<_KindNotifier, CatalogKind>(
  _KindNotifier.new,
);

class _KindNotifier extends Notifier<CatalogKind> {
  @override
  CatalogKind build() => CatalogKind.system;

  void choose(CatalogKind kind) => state = kind;
}

/// The education catalog: systems, grades, tracks, the grade-track
/// options, subjects, the subjects of each track and academic years.
/// Platform owners add, rename and turn items off; nothing is deleted, so
/// existing profiles, branches and classes keep what they use.
class CatalogPage extends ConsumerWidget {
  const CatalogPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    final kind = ref.watch(_kindProvider);
    final owner = ref.watch(identityProvider).isOwner;
    final busy = ref.watch(adminActionsProvider);
    final actions = ref.read(adminActionsProvider.notifier);
    return PageBody(
      children: [
        const AppMessageBanner(
          message:
              'These lists feed the student app and both dashboards. Turning '
              'an item off stops new choices of it (new profiles, branches and '
              'classes); records that already use it keep it. Nothing is '
              'deleted.',
          tone: AppBannerTone.info,
        ),
        if (!owner) ...[
          const SizedBox(height: AppSpacing.s8),
          const OwnerOnlyNote(
            'Read only: catalog changes are for platform owners.',
          ),
        ],
        const SizedBox(height: AppSpacing.s16),
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          children: [
            // Areas have their own section (Geography): governorates, Arabic
            // names, coordinates and usage.
            for (final k in CatalogKind.values.where(
              (k) => k != CatalogKind.area,
            ))
              ChoiceChip(
                label: Text(
                  '${k.label} (${catalog.value?.of(k).length ?? '…'})',
                ),
                selected: k == kind,
                onSelected: (_) => ref.read(_kindProvider.notifier).choose(k),
              ),
          ],
        ),
        SectionTitle(
          kind.label,
          trailing: owner
              ? FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: Text(kind.isLink ? 'Add a link' : 'Add'),
                  onPressed: busy || !catalog.hasValue
                      ? null
                      : () => unawaited(
                          _add(context, ref, kind, catalog.requireValue),
                        ),
                )
              : null,
        ),
        if (kind == CatalogKind.subject) ...[
          const AppMessageBanner(
            message:
                'Students see a subject in their Home bar when their track '
                'lists it. After adding a subject, link it to its tracks under '
                '"Track subjects". A track with no list shows every subject.',
            tone: AppBannerTone.info,
          ),
          const SizedBox(height: AppSpacing.s8),
        ],
        ...inlineAsync(
          value: catalog,
          what: 'the catalog',
          builder: (c) => [
            if (c.of(kind).isEmpty)
              const EmptyNote(icon: Icons.category_outlined, title: 'None yet'),
            for (final e in c.of(kind))
              ListRow(
                title: e.name,
                pills: [
                  StatusPill(
                    e.active ? 'On' : 'Off',
                    tone: e.active ? PillTone.good : PillTone.neutral,
                  ),
                  if (e.kind == CatalogKind.subject &&
                      e.active &&
                      !c.listedSubjects.contains(e.id))
                    const StatusPill('On no track list'),
                ],
                subtitle: [
                  ?e.nameAr,
                  ?e.detail,
                  if (e.used != null) 'used by ${e.used}',
                  'id ${e.id}',
                ].join(' · '),
                leading: e.kind == CatalogKind.subject
                    ? AppSubjectIcon(AppSubjectGlyph.fromKey(e.iconKey))
                    : null,
                trailing: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.s8,
                  children: [
                    if (owner && !e.kind.isLink)
                      IconButton(
                        tooltip: e.hasArabicName ? 'Edit names' : 'Rename',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: busy
                            ? null
                            : () => unawaited(_rename(context, ref, e)),
                      ),
                    Semantics(
                      label: '${e.name}: ${e.active ? 'on' : 'off'}',
                      child: Switch(
                        value: e.active,
                        onChanged: !owner || busy
                            ? null
                            : (v) => unawaited(
                                runAndShow(
                                  context,
                                  actions.setCatalogActive(
                                    e.kind,
                                    e.id,
                                    active: v,
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    CatalogEntry e,
  ) async {
    final values = await askFields(
      context,
      title: e.hasArabicName ? 'Edit names' : 'Rename',
      message:
          'The new name shows everywhere this item is used. Its id stays '
          '${e.id}.',
      fields: [
        FieldSpec('Name', initial: e.name, maxLength: 60),
        if (e.hasArabicName)
          FieldSpec(
            'Arabic name (optional)',
            initial: e.nameAr ?? '',
            maxLength: 60,
            required: false,
          ),
        if (e.hasIcon)
          FieldSpec(
            'Icon',
            initial: e.iconKey ?? '',
            required: false,
            choices: _iconChoices(e.iconKey),
          ),
      ],
      confirmLabel: 'Save',
    );
    if (values == null || !context.mounted) return;
    await runAndShow(
      context,
      ref
          .read(adminActionsProvider.notifier)
          .saveCatalog(
            e.kind,
            id: e.id,
            data: {
              if (e.kind == CatalogKind.year)
                'label': values[0]
              else
                'name': values[0],
              // Sent empty to remove it.
              if (e.hasArabicName) 'name_ar': values[1],
              if (e.hasIcon) 'icon_key': values.last,
            },
          ),
    );
  }

  Future<void> _add(
    BuildContext context,
    WidgetRef ref,
    CatalogKind kind,
    Catalog catalog,
  ) async {
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (_) => _AddDialog(kind: kind, catalog: catalog),
    );
    if (data == null || !context.mounted) return;
    await runAndShow(
      context,
      ref
          .read(adminActionsProvider.notifier)
          .saveCatalog(kind, id: null, data: data),
    );
  }
}

/// The icons a subject can have, by the key stored with it. Empty is the
/// neutral default. A key this build does not know is kept as it is.
List<DropdownMenuItem<String>> _iconChoices(String? current) {
  DropdownMenuItem<String> item(String key, String label) => DropdownMenuItem(
    value: key,
    child: Row(
      children: [
        AppSubjectIcon(AppSubjectGlyph.fromKey(key), size: 20),
        const SizedBox(width: AppSpacing.s8),
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
      ],
    ),
  );
  const labels = {
    'atom': 'Atom (physics)',
    'flask': 'Flask (chemistry)',
    'calculator': 'Calculator (math)',
    'book': 'Open book (English)',
    'quill': 'Quill (Arabic)',
    'microscope': 'Microscope (biology)',
    'history': 'History',
    'globe': 'Globe (geography)',
    'language': 'Languages',
    'idea': 'Light bulb (philosophy)',
    'chart': 'Chart (statistics)',
    'science': 'Science',
    'computer': 'Computer',
    'economics': 'Economics',
    'palette': 'Palette (art)',
  };
  return [
    item('', 'Default icon'),
    for (final e in labels.entries) item(e.key, e.value),
    if (current != null && current.isNotEmpty && !labels.containsKey(current))
      item(current, current),
  ];
}

/// The fields a new item of [kind] needs; links choose existing items.
class _AddDialog extends StatefulWidget {
  const _AddDialog({required this.kind, required this.catalog});

  final CatalogKind kind;
  final Catalog catalog;

  @override
  State<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<_AddDialog> {
  final _name = TextEditingController();
  final _nameAr = TextEditingController();
  final _extra = TextEditingController();
  final _extra2 = TextEditingController();
  final _picks = <CatalogKind, String?>{};
  String _icon = '';
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _nameAr.dispose();
    _extra.dispose();
    _extra2.dispose();
    super.dispose();
  }

  List<CatalogKind> get _choices => switch (widget.kind) {
    CatalogKind.track => const [CatalogKind.system],
    CatalogKind.trackOption => const [
      CatalogKind.system,
      CatalogKind.grade,
      CatalogKind.track,
    ],
    CatalogKind.trackSubject => const [CatalogKind.track, CatalogKind.subject],
    _ => const [],
  };

  /// The items offered for [kind]. Linking a track to a grade offers only the
  /// chosen system's tracks.
  List<CatalogEntry> _options(CatalogKind kind) {
    final system = _picks[CatalogKind.system];
    return [
      for (final e in widget.catalog.choices(kind))
        if (widget.kind != CatalogKind.trackOption ||
            kind != CatalogKind.track ||
            (system != null && e.parentId == system))
          e,
    ];
  }

  void _submit() {
    final k = widget.kind;
    final name = _name.text.trim();
    if (!k.isLink && name.isEmpty) {
      setState(() => _error = 'Enter a name.');
      return;
    }
    for (final c in _choices) {
      if (_picks[c] == null) {
        setState(() => _error = 'Choose the ${c.label.toLowerCase()} item.');
        return;
      }
    }
    final dateRule = RegExp(r'^\d{4}-\d{2}-\d{2}$');
    if (k == CatalogKind.year &&
        (!dateRule.hasMatch(_extra.text.trim()) ||
            !dateRule.hasMatch(_extra2.text.trim()))) {
      setState(() => _error = 'Write both dates as YYYY-MM-DD.');
      return;
    }
    if (k == CatalogKind.grade && int.tryParse(_extra.text.trim()) == null) {
      setState(() => _error = 'Enter the grade level as a number.');
      return;
    }
    Navigator.of(context).pop(<String, Object?>{
      if (k == CatalogKind.year) 'label': name else if (!k.isLink) 'name': name,
      if (_nameAr.text.trim().isNotEmpty) 'name_ar': _nameAr.text.trim(),
      if (_icon.isNotEmpty) 'icon_key': _icon,
      if (k == CatalogKind.area) 'governorate': _extra.text.trim(),
      if (k == CatalogKind.grade) 'level': int.parse(_extra.text.trim()),
      if (k == CatalogKind.year) ...{
        'starts_on': _extra.text.trim(),
        'ends_on': _extra2.text.trim(),
      },
      if (_picks[CatalogKind.system] != null)
        'system_id': _picks[CatalogKind.system],
      if (_picks[CatalogKind.grade] != null)
        'grade_id': _picks[CatalogKind.grade],
      if (_picks[CatalogKind.track] != null)
        'track_id': _picks[CatalogKind.track],
      if (_picks[CatalogKind.subject] != null)
        'subject_id': _picks[CatalogKind.subject],
    });
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.kind;
    return AlertDialog(
      title: Text('Add to ${k.label.toLowerCase()}'),
      scrollable: true,
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!k.isLink)
              TextField(
                controller: _name,
                autofocus: true,
                maxLength: 60,
                decoration: InputDecoration(
                  labelText: k == CatalogKind.year ? 'Label' : 'Name',
                  hintText: k == CatalogKind.year ? '2027–2028' : null,
                ),
              ),
            if (widget.catalog.takesArabicName(k))
              TextField(
                controller: _nameAr,
                maxLength: 60,
                textDirection: TextDirection.rtl,
                decoration: const InputDecoration(
                  labelText: 'Arabic name (optional)',
                ),
              ),
            if (k == CatalogKind.subject && widget.catalog.takesIcon(k)) ...[
              const SizedBox(height: AppSpacing.s8),
              DropdownButtonFormField<String>(
                initialValue: _icon,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Icon'),
                items: _iconChoices(null),
                onChanged: (v) => _icon = v ?? '',
              ),
            ],
            if (k == CatalogKind.area)
              TextField(
                controller: _extra,
                decoration: const InputDecoration(
                  labelText: 'Governorate',
                  hintText: 'Cairo',
                ),
              ),
            if (k == CatalogKind.grade)
              TextField(
                controller: _extra,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Level (order)'),
              ),
            if (k == CatalogKind.year) ...[
              TextField(
                controller: _extra,
                decoration: const InputDecoration(
                  labelText: 'Starts on (YYYY-MM-DD)',
                ),
              ),
              TextField(
                controller: _extra2,
                decoration: const InputDecoration(
                  labelText: 'Ends on (YYYY-MM-DD)',
                ),
              ),
            ],
            for (final (i, c) in _choices.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.s16),
              DropdownButtonFormField<String>(
                // Rebuilt when the system changes, so its track list does too.
                key: ValueKey('$c:${_picks[CatalogKind.system]}'),
                initialValue: _picks[c],
                // Long names ("Engineering and Computer Science") must fit.
                isExpanded: true,
                decoration: InputDecoration(labelText: c.label),
                items: [
                  for (final e in _options(c))
                    DropdownMenuItem(
                      value: e.id,
                      child: Text(e.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() {
                  _picks[c] = v;
                  // A track of the system chosen before no longer applies.
                  if (c == CatalogKind.system) _picks.remove(CatalogKind.track);
                }),
              ),
            ],
            if (k == CatalogKind.trackSubject)
              if (_picks[CatalogKind.track] case final track?
                  when !widget.catalog.hasSubjectList(track)) ...[
                const SizedBox(height: AppSpacing.s12),
                const AppMessageBanner(
                  message:
                      'This track has no subject list yet, so its students '
                      'see every subject. After this link they see only the '
                      'linked ones: add every subject the track studies.',
                  tone: AppBannerTone.warning,
                ),
              ],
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
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Add')),
      ],
    );
  }
}
