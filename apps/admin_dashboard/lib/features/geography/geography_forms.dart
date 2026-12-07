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

/// The add and edit dialogs of the Geography page, laid out with the design
/// system's spacing: every field has its label above it, groups are separated
/// so counters and messages never touch the next field, and the coordinates
/// sit side by side only when there is room.

/// Keys of the fields, for tests and automation.
const Key geoNameFieldKey = Key('geo-name');
const Key geoNameArFieldKey = Key('geo-name-ar');
const Key geoOrderFieldKey = Key('geo-order');
const Key geoLatitudeFieldKey = Key('geo-latitude');
const Key geoLongitudeFieldKey = Key('geo-longitude');
const Key geoGovernorateFieldKey = Key('geo-governorate');

/// Space between two field groups.
const double _groupGap = AppSpacing.s16;

/// The narrowest content on which latitude and longitude share a line.
const double _coordinatesSideBySide = 420;

String? _blank(String s) => s.trim().isEmpty ? null : s.trim();

Future<void> showGovernorateForm(
  BuildContext context,
  WidgetRef ref,
  GeoGovernorate? existing,
) async {
  final values = await showDialog<_GovernorateValues>(
    context: context,
    builder: (_) => _GovernorateForm(existing: existing),
  );
  if (values == null || !context.mounted) return;
  await runAndShow(
    context,
    ref
        .read(adminActionsProvider.notifier)
        .saveGovernorate(
          id: existing?.id,
          data: {
            'name': values.name,
            'name_ar': _blank(values.nameAr),
            'sort_order': _blank(values.order),
            'country_id': existing?.countryId ?? 'egypt',
          },
        ),
  );
}

Future<void> showAreaForm(
  BuildContext context,
  Geography geography,
  GeoArea? existing, {
  String? preferGovernorate,
}) => showDialog<void>(
  context: context,
  builder: (_) => _AreaForm(
    geography: geography,
    existing: existing,
    preferGovernorate: preferGovernorate,
  ),
);

/// The frame both dialogs share: title, room before the first field, a
/// scrolling body and room before the buttons.
class _FormDialog extends StatelessWidget {
  const _FormDialog({
    required this.title,
    required this.children,
    required this.actions,
  });

  final String title;
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s24,
      ),
      titlePadding: const EdgeInsets.fromLTRB(
        AppSpacing.s24,
        AppSpacing.s24,
        AppSpacing.s24,
        0,
      ),
      contentPadding: const EdgeInsets.fromLTRB(
        AppSpacing.s24,
        AppSpacing.s24,
        AppSpacing.s24,
        0,
      ),
      actionsPadding: const EdgeInsets.all(AppSpacing.s24),
      title: Text(title),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
      actions: actions,
    );
  }
}

/// A field with its label above it. The label is read as part of the field.
class _Labelled extends StatelessWidget {
  const _Labelled({
    required this.label,
    required this.child,
    this.optional = false,
  });

  final String label;
  final Widget child;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final text = optional ? '$label (optional)' : label;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(child: Text(text, style: context.appText.labelLarge)),
        const SizedBox(height: AppSpacing.s8),
        Semantics(label: text, child: child),
      ],
    );
  }
}

class _FormError extends StatelessWidget {
  const _FormError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.s16),
    child: Text(
      message,
      style: context.appText.bodyMedium.copyWith(
        color: Theme.of(context).colorScheme.error,
      ),
    ),
  );
}

typedef _GovernorateValues = ({String name, String nameAr, String order});

class _GovernorateForm extends StatefulWidget {
  const _GovernorateForm({required this.existing});

  final GeoGovernorate? existing;

  @override
  State<_GovernorateForm> createState() => _GovernorateFormState();
}

class _GovernorateFormState extends State<_GovernorateForm> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _nameAr = TextEditingController(text: widget.existing?.nameAr);
  late final _order = TextEditingController(
    text: widget.existing?.sortOrder.toString(),
  );
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _nameAr.dispose();
    _order.dispose();
    super.dispose();
  }

  void _submit() {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Fill in "English name".');
      return;
    }
    Navigator.of(context).pop((
      name: _name.text.trim(),
      nameAr: _nameAr.text.trim(),
      order: _order.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return _FormDialog(
      title: existing == null ? 'Add a governorate' : 'Edit ${existing.name}',
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(existing == null ? 'Add' : 'Save'),
        ),
      ],
      children: [
        Text(
          'Egypt is the supported country. The Arabic name is searched '
          'alongside the English one.',
          style: context.appText.bodyMedium.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(height: _groupGap),
        _Labelled(
          label: 'English name',
          child: TextField(
            key: geoNameFieldKey,
            controller: _name,
            autofocus: true,
            maxLength: 60,
          ),
        ),
        const SizedBox(height: _groupGap),
        _Labelled(
          label: 'Arabic name',
          optional: true,
          child: TextField(
            key: geoNameArFieldKey,
            controller: _nameAr,
            maxLength: 60,
            textDirection: TextDirection.rtl,
          ),
        ),
        const SizedBox(height: _groupGap),
        _Labelled(
          label: 'Display order',
          optional: true,
          child: TextField(
            key: geoOrderFieldKey,
            controller: _order,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              helperText: 'A whole number. Empty: last.',
            ),
          ),
        ),
        if (_error != null) _FormError(_error!),
      ],
    );
  }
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

  Widget _coordinate(
    Key key,
    String label,
    String example,
    TextEditingController controller,
  ) => _Labelled(
    label: label,
    optional: true,
    child: TextField(
      key: key,
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
        signed: true,
      ),
      decoration: InputDecoration(hintText: example),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    final used = widget.existing?.inUse ?? false;
    final governorates = [
      for (final g in widget.geography.governorates)
        if (g.active || g.id == widget.existing?.governorateId) g,
    ];
    final exact = _similar.any((s) => s.exact && s.sameGovernorate);
    final latitude = _coordinate(
      geoLatitudeFieldKey,
      'Latitude',
      'for example 30.0809',
      _lat,
    );
    final longitude = _coordinate(
      geoLongitudeFieldKey,
      'Longitude',
      'for example 31.2433',
      _lng,
    );
    return _FormDialog(
      title: editing ? 'Edit ${widget.existing!.name}' : 'Add an area',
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
      children: [
        _Labelled(
          label: 'Governorate',
          child: DropdownButtonFormField<String>(
            key: geoGovernorateFieldKey,
            initialValue: _gov,
            isExpanded: true,
            decoration: InputDecoration(
              helperText: used
                  ? 'In use: it keeps its governorate (turn it off instead).'
                  : null,
              helperMaxLines: 3,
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
        ),
        const SizedBox(height: _groupGap),
        _Labelled(
          label: 'English name',
          child: TextField(
            key: geoNameFieldKey,
            controller: _name,
            autofocus: true,
            maxLength: 60,
            onChanged: (_) => unawaited(_checkSimilar()),
          ),
        ),
        const SizedBox(height: _groupGap),
        _Labelled(
          label: 'Arabic name',
          optional: true,
          child: TextField(
            key: geoNameArFieldKey,
            controller: _nameAr,
            maxLength: 60,
            textDirection: TextDirection.rtl,
            onChanged: (_) => unawaited(_checkSimilar()),
          ),
        ),
        if (_similar.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s16),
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
        const SizedBox(height: _groupGap),
        LayoutBuilder(
          builder: (context, constraints) =>
              constraints.maxWidth >= _coordinatesSideBySide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: latitude),
                    const SizedBox(width: AppSpacing.s16),
                    Expanded(child: longitude),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    latitude,
                    const SizedBox(height: _groupGap),
                    longitude,
                  ],
                ),
        ),
        const SizedBox(height: _groupGap),
        _Labelled(
          label: 'Display order',
          optional: true,
          child: TextField(
            key: geoOrderFieldKey,
            controller: _order,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              helperText: 'A whole number. Empty: last.',
            ),
          ),
        ),
        if (_error != null) _FormError(_error!),
      ],
    );
  }
}
