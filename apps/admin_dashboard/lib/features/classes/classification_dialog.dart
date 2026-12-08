import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';

import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_dashboard_kit/class_catalog.dart';

/// The legacy review of one class: the administrator chooses the system,
/// tracks and academic year (the class's grades and subject stay the
/// center's), with a reason for the audit log. Suggestions are shown as hints
/// only; nothing is filled in for the administrator.
Future<void> showClassificationDialog(BuildContext context, ClassRow row) =>
    showDialog<void>(
      context: context,
      builder: (_) => _ClassificationDialog(row: row),
    );

class _ClassificationDialog extends ConsumerStatefulWidget {
  const _ClassificationDialog({required this.row});

  final ClassRow row;

  @override
  ConsumerState<_ClassificationDialog> createState() =>
      _ClassificationDialogState();
}

class _ClassificationDialogState extends ConsumerState<_ClassificationDialog> {
  late String? system = widget.row.classification?.systemId;
  late TrackScope? scope = widget.row.classification?.trackScope;
  late final Set<String> tracks = {...?widget.row.classification?.trackIds};
  late String? year = widget.row.classification?.academicYearId;
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save(ClassCatalog catalog) async {
    final grades = widget.row.gradeIds;
    final scopes = system == null
        ? const <TrackScope>[]
        : catalog.scopesFor(system!, grades);
    final effective = scopes.length == 1 ? scopes.single : scope;
    final trackList = effective == TrackScope.listed
        ? tracks.toList()
        : <String>[];
    final problem = catalog.problem(
      systemId: system,
      gradeIds: grades,
      scope: effective,
      trackIds: trackList,
      subjectId: widget.row.subjectId,
      yearId: year,
    );
    if (problem != null) {
      setState(() => _error = classificationMessage(problem));
      return;
    }
    if (_reason.text.trim().length < 3) {
      setState(() => _error = 'Write a reason (it goes into the audit log).');
      return;
    }
    final r = await ref
        .read(adminActionsProvider.notifier)
        .classifyClass(
          widget.row.id,
          ClassClassification(
            systemId: system!,
            trackScope: effective!,
            trackIds: trackList,
            academicYearId: year!,
          ),
          _reason.text.trim(),
        );
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop();
      showResult(context, r);
    } else {
      setState(() => _error = r.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(classCatalogProvider);
    final busy = ref.watch(adminActionsProvider);
    final row = widget.row;
    return AlertDialog(
      title: Text(
        row.classified ? 'Change the classification' : 'Classify this class',
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: inlineAsync(
              value: catalog,
              what: 'the catalog',
              builder: (c) {
                final sys = system;
                final scopes = sys == null
                    ? const <TrackScope>[]
                    : c.scopesFor(sys, row.gradeIds);
                final offered = sys == null
                    ? const <CatalogTrack>[]
                    : c.tracksFor(sys, row.gradeIds);
                return [
                  Text(row.title, style: context.appText.titleMedium),
                  Text(
                    '${row.centerName ?? 'Independent class'} · grades '
                    '${row.gradeNames.isEmpty ? 'none' : row.gradeNames.join(', ')}',
                    style: context.appText.bodyMedium.copyWith(
                      color: context.appColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  if (!row.classified)
                    AppMessageBanner(
                      message:
                          'Confirm the classification with the center before '
                          'saving: nothing is assumed for an existing class. '
                          '${row.suggestions.isEmpty ? '' : 'Hints from the catalog: ${[for (final h in row.suggestions) '${h.system}${h.needsTracks ? ' (tracks that fit: ${h.tracks.isEmpty ? 'none' : h.tracks.join(', ')})' : ' (no tracks for these grades)'}'].join('; ')}.'}',
                      tone: AppBannerTone.info,
                    ),
                  const SizedBox(height: AppSpacing.s12),
                  DropdownButtonFormField<String>(
                    initialValue: sys,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Education system',
                    ),
                    items: [
                      for (final s in c.systems)
                        DropdownMenuItem(value: s.id, child: Text(s.name)),
                    ],
                    onChanged: (v) => setState(() {
                      system = v;
                      scope = null;
                      tracks.clear();
                    }),
                  ),
                  if (sys != null) ...[
                    const SizedBox(height: AppSpacing.s12),
                    if (scopes.length == 1)
                      Text(
                        'These grades have no tracks in this system.',
                        style: context.appText.bodyMedium,
                      )
                    else ...[
                      Wrap(
                        spacing: AppSpacing.s8,
                        children: [
                          ChoiceChip(
                            label: const Text('All tracks'),
                            selected: scope == TrackScope.all,
                            onSelected: (_) => setState(() {
                              scope = TrackScope.all;
                              tracks.clear();
                            }),
                          ),
                          ChoiceChip(
                            label: const Text('Only some tracks'),
                            selected: scope == TrackScope.listed,
                            onSelected: (_) =>
                                setState(() => scope = TrackScope.listed),
                          ),
                        ],
                      ),
                      if (scope == TrackScope.listed)
                        Wrap(
                          spacing: AppSpacing.s8,
                          children: [
                            for (final t in offered)
                              FilterChip(
                                label: Text(t.name),
                                selected: tracks.contains(t.id),
                                onSelected: (on) => setState(
                                  () => on
                                      ? tracks.add(t.id)
                                      : tracks.remove(t.id),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ],
                  const SizedBox(height: AppSpacing.s12),
                  DropdownButtonFormField<String>(
                    initialValue: c.years.any((y) => y.id == year)
                        ? year
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Academic year',
                    ),
                    items: [
                      for (final y in c.years)
                        DropdownMenuItem(value: y.id, child: Text(y.label)),
                    ],
                    onChanged: (v) => setState(() => year = v),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  TextField(
                    controller: _reason,
                    maxLength: 300,
                    decoration: const InputDecoration(
                      labelText: 'Reason (recorded in the audit log)',
                      hintText:
                          'For example: confirmed with the center by phone',
                    ),
                  ),
                  if (_error != null)
                    Text(
                      _error!,
                      style: context.appText.bodyMedium.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ];
              },
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: busy || !catalog.hasValue
              ? null
              : () => unawaited(_save(catalog.requireValue)),
          child: const Text('Save the classification'),
        ),
      ],
    );
  }
}
