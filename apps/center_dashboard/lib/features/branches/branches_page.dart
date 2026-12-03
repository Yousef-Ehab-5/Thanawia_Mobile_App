import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/search_text.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/center_management_repository.dart';
import 'package:thanawia_center_dashboard/features/setup/setup_notifier.dart';
import 'package:thanawia_dashboard_kit/centered_panel.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// Branches (Phase 4B): add a branch, edit its name, area, address and
/// opening hours, list it or archive it. The server refuses to hide a branch
/// that still has listed classes, so no student sees a class at a hidden
/// branch.
class BranchesPage extends ConsumerWidget {
  const BranchesPage({
    required this.centerId,
    required this.canEdit,
    super.key,
  });

  final String centerId;

  /// Owners manage branches; staff see them (the server checks it too).
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setup = ref.watch(centerSetupProvider(centerId));
    return switch (setup) {
      AsyncData(:final value) => _Branches(
        centerId: centerId,
        setup: value,
        canEdit: canEdit,
      ),
      AsyncError(:final error) => CenteredPanel(
        child: AppStateView(
          icon: Icons.cloud_off_outlined,
          title: error is LoadFailure && error.offline
              ? 'You\'re offline'
              : 'We couldn\'t load your branches',
          message: 'Check your connection and try again.',
          actionLabel: 'Try again',
          onAction: () => ref.invalidate(centerSetupProvider(centerId)),
        ),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _Branches extends ConsumerWidget {
  const _Branches({
    required this.centerId,
    required this.setup,
    required this.canEdit,
  });

  final String centerId;
  final CenterSetup setup;
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(centerSetupProvider(centerId).notifier);
    Future<void> save(BranchForm form, {BranchRow? existing}) async {
      final r = await notifier.run(
        (repo) => repo.saveBranch(
          centerId: centerId,
          branchId: existing?.id,
          name: form.name,
          areaId: form.areaId,
          address: form.address,
          openingInformation: form.openingInformation,
          status: form.status,
        ),
      );
      if (context.mounted) {
        showDecisionMessage(
          context,
          ok: r.ok,
          message: r.ok ? 'Branch saved.' : r.message,
        );
      }
    }

    return PageBody(
      children: [
        if (!canEdit)
          Text(
            'Only the center\'s owner adds or changes branches.',
            style: context.appText.bodyMedium.copyWith(
              color: context.appColors.textSecondary,
            ),
          )
        else
          Align(
            alignment: Alignment.centerLeft,
            child: AppPrimaryButton(
              label: 'New branch',
              icon: Icons.add,
              onPressed: () => unawaited(() async {
                final form = await showBranchDialog(
                  context,
                  areas: setup.areas,
                );
                if (form != null) await save(form);
              }()),
            ),
          ),
        const SizedBox(height: AppSpacing.s16),
        if (setup.branchDetails.isEmpty)
          const AppStateView(
            icon: Icons.store_mall_directory_outlined,
            title: 'No branches yet',
            message: 'Add the branches where your classes take place.',
          )
        else
          for (final b in setup.branchDetails) ...[
            _BranchCard(
              canEdit: canEdit,
              branch: b,
              areaName: [
                for (final a in setup.areas)
                  if (a.id == b.areaId) a.label,
              ].firstOrNull,
              listedClasses: setup.classes
                  .where((c) => c.branchId == b.id && c.status == 'published')
                  .length,
              allClasses: setup.classes.where((c) => c.branchId == b.id).length,
              onEdit: () => unawaited(() async {
                final form = await showBranchDialog(
                  context,
                  areas: setup.areas,
                  existing: b,
                );
                if (form != null) await save(form, existing: b);
              }()),
              onLocation: () => unawaited(() async {
                final position = await showLocationDialog(context, b);
                if (position == null) return;
                final r = await notifier.run(
                  (repo) => repo.saveBranchLocation(
                    b.id,
                    latitude: position.$1,
                    longitude: position.$2,
                  ),
                );
                if (context.mounted) {
                  showDecisionMessage(
                    context,
                    ok: r.ok,
                    message: r.ok ? 'Map position saved.' : r.message,
                  );
                }
              }()),
              onStatus: (status) => unawaited(
                save(
                  BranchForm(
                    name: b.name,
                    areaId: b.areaId,
                    address: b.address,
                    openingInformation: b.openingInformation,
                    status: status,
                  ),
                  existing: b,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
          ],
      ],
    );
  }
}

class _BranchCard extends StatelessWidget {
  const _BranchCard({
    required this.canEdit,
    required this.branch,
    required this.areaName,
    required this.listedClasses,
    required this.allClasses,
    required this.onEdit,
    required this.onStatus,
    required this.onLocation,
  });

  final bool canEdit;
  final VoidCallback onLocation;
  final BranchRow branch;
  final String? areaName;
  final int listedClasses;
  final int allClasses;
  final VoidCallback onEdit;
  final ValueChanged<String> onStatus;

  @override
  Widget build(BuildContext context) {
    final b = branch;
    final (label, tone) = switch (b.status) {
      'published' => ('Listed', AppBadgeTone.success),
      'unlisted' => ('Archived', AppBadgeTone.neutral),
      _ => ('Draft', AppBadgeTone.warning),
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.s12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(b.name, style: context.appText.titleMedium),
              AppStatusBadge(label: label, tone: tone),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Wrap(
            spacing: AppSpacing.s24,
            runSpacing: AppSpacing.s8,
            children: [
              LabeledValue('Area', areaName ?? '—'),
              LabeledValue('Address', b.address ?? 'Not set'),
              LabeledValue('Opening hours', b.openingInformation ?? 'Not set'),
              LabeledValue('Classes', '$listedClasses listed of $allClasses'),
              LabeledValue(
                'Map position',
                b.latitude == null
                    ? 'Not set'
                    : '${b.latitude!.toStringAsFixed(5)}, '
                          '${b.longitude!.toStringAsFixed(5)}',
              ),
              LabeledValue(
                'Address checked by Thanawia',
                b.addressVerifiedOn == null
                    ? 'Not yet'
                    : fmtDateYear(
                        CalendarDate(
                          b.addressVerifiedOn!.year,
                          b.addressVerifiedOn!.month,
                          b.addressVerifiedOn!.day,
                        ),
                      ),
              ),
            ],
          ),
          if (canEdit) ...[
            const SizedBox(height: AppSpacing.s12),
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                AppSecondaryButton(label: 'Edit', onPressed: onEdit),
                AppSecondaryButton(
                  label: 'Map position',
                  onPressed: onLocation,
                ),
                if (b.status != 'published')
                  AppTonalButton(
                    label: 'List for students',
                    onPressed: () => onStatus('published'),
                  ),
                if (b.status != 'unlisted')
                  AppSecondaryButton(
                    label: 'Archive',
                    onPressed: () => onStatus('unlisted'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

final class BranchForm {
  const BranchForm({
    required this.name,
    required this.areaId,
    required this.address,
    required this.openingInformation,
    required this.status,
  });

  final String name;
  final String areaId;
  final String? address;
  final String? openingInformation;
  final String status;
}

Future<BranchForm?> showBranchDialog(
  BuildContext context, {
  required List<AreaChoice> areas,
  BranchRow? existing,
}) => showDialog<BranchForm>(
  context: context,
  builder: (_) => _BranchDialog(areas: areas, existing: existing),
);

class _BranchDialog extends StatefulWidget {
  const _BranchDialog({required this.areas, this.existing});

  final List<AreaChoice> areas;
  final BranchRow? existing;

  @override
  State<_BranchDialog> createState() => _BranchDialogState();
}

class _BranchDialogState extends State<_BranchDialog> {
  late final name = TextEditingController(text: widget.existing?.name ?? '');
  late final address = TextEditingController(
    text: widget.existing?.address ?? '',
  );
  late final hours = TextEditingController(
    text: widget.existing?.openingInformation ?? '',
  );
  late String? area = widget.existing?.areaId;

  String? _areaHelp() {
    if (widget.areas.where((a) => a.active).isEmpty) {
      return 'No areas are available yet. An administrator adds them in the '
          'Admin Dashboard.';
    }
    return null;
  }

  String? error;

  @override
  void dispose() {
    name.dispose();
    address.dispose();
    hours.dispose();
    super.dispose();
  }

  void _save() {
    if (name.text.trim().isEmpty || area == null) {
      setState(() => error = 'Write the branch name and choose its area.');
      return;
    }
    String? text(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    Navigator.of(context).pop(
      BranchForm(
        name: name.text.trim(),
        areaId: area!,
        address: text(address),
        openingInformation: text(hours),
        // A new branch starts as a draft; it is listed from its card.
        status: widget.existing?.status ?? 'draft',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'New branch' : 'Edit branch'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Branch name'),
              ),
              // Areas come from the database (Admin Dashboard, Geography). The
              // list can be long, so it is searched in English or Arabic; an
              // area that was switched off is offered only to the branch that
              // already has it.
              DropdownMenu<String>(
                initialSelection: area,
                expandedInsets: EdgeInsets.zero,
                label: const Text('Area'),
                enableFilter: true,
                requestFocusOnTap: true,
                helperText: _areaHelp(),
                filterCallback: (entries, filter) {
                  final needle = normalizeSearchText(filter);
                  if (needle.isEmpty) return entries;
                  return [
                    for (final e in entries)
                      if (normalizeSearchText(e.label).contains(needle)) e,
                  ];
                },
                dropdownMenuEntries: [
                  for (final a in widget.areas)
                    if (a.active || a.id == widget.existing?.areaId)
                      DropdownMenuEntry(
                        value: a.id,
                        // Both languages are in the label so a search matches
                        // either; the list shows the English place first.
                        label: [
                          a.label,
                          if (a.nameAr != null) a.nameAr!,
                          if (!a.active) '(no longer offered)',
                        ].join('  ·  '),
                      ),
                ],
                onSelected: (v) => setState(() => area = v),
              ),
              const SizedBox(height: AppSpacing.s12),
              TextField(
                controller: address,
                maxLength: 300,
                decoration: const InputDecoration(labelText: 'Address'),
              ),
              TextField(
                controller: hours,
                maxLength: 300,
                decoration: const InputDecoration(
                  labelText: 'Opening hours (optional)',
                ),
              ),
              if (error != null)
                Text(
                  error!,
                  style: context.appText.bodyMedium.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save branch')),
      ],
    );
  }
}

/// Asks a branch's position on the map (decimal degrees, as copied from a map
/// app). Both empty clears it. Changing it clears Thanawia's address check.
Future<(double?, double?)?> showLocationDialog(
  BuildContext context,
  BranchRow branch,
) => showDialog<(double?, double?)>(
  context: context,
  builder: (_) => _LocationDialog(branch: branch),
);

class _LocationDialog extends StatefulWidget {
  const _LocationDialog({required this.branch});

  final BranchRow branch;

  @override
  State<_LocationDialog> createState() => _LocationDialogState();
}

class _LocationDialogState extends State<_LocationDialog> {
  late final _lat = TextEditingController(
    text: widget.branch.latitude?.toString() ?? '',
  );
  late final _lng = TextEditingController(
    text: widget.branch.longitude?.toString() ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _lat.dispose();
    _lng.dispose();
    super.dispose();
  }

  void _save() {
    final lat = _lat.text.trim();
    final lng = _lng.text.trim();
    if (lat.isEmpty && lng.isEmpty) {
      Navigator.of(context).pop((null, null));
      return;
    }
    final a = double.tryParse(lat);
    final b = double.tryParse(lng);
    if (a == null || b == null || a.abs() > 90 || b.abs() > 180) {
      setState(
        () => _error =
            'Enter both numbers, for example 30.0444 and 31.2357, or leave '
            'both empty.',
      );
      return;
    }
    Navigator.of(context).pop((a, b));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Map position of ${widget.branch.name}'),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Copy the position from a map app (decimal degrees). Thanawia '
            'checks the address again after a change.',
            style: context.appText.bodyMedium.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          TextField(
            controller: _lat,
            decoration: const InputDecoration(labelText: 'Latitude'),
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          TextField(
            controller: _lng,
            decoration: InputDecoration(
              labelText: 'Longitude',
              errorText: _error,
              errorMaxLines: 3,
            ),
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save position')),
    ],
  );
}
