import 'package:flutter/material.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia_dashboard_kit/class_catalog.dart';
import 'package:thanawia_dashboard_kit/independence_words.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';

const _days = [
  'saturday',
  'sunday',
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
];

/// What the form chooses from, all read from the server.
final class ClassFormOptions {
  const ClassFormOptions({
    required this.catalog,
    required this.subjectIds,
    required this.areas,
    required this.branches,
  });

  factory ClassFormOptions.fromJson(
    Map<String, Object?> catalog,
    Map<String, Object?> extras,
  ) => ClassFormOptions(
    catalog: ClassCatalog.fromJson(catalog.cast<String, dynamic>()),
    subjectIds: {
      for (final s in extras['subjects'] as List<Object?>? ?? const []) '$s',
    },
    areas: {
      for (final a in rowsOf(extras['areas']))
        '${a['id']}': '${a['governorate']} · ${a['name']}',
    },
    branches: {
      for (final b in rowsOf(extras['branches']))
        '${b['id']}': '${b['center']} · ${b['name']}',
    },
  );

  final ClassCatalog catalog;

  /// The subjects Thanawia approved for this teacher.
  final Set<String> subjectIds;
  final Map<String, String> areas;

  /// Branches of the centers the teacher is active in.
  final Map<String, String> branches;
}

/// The full class form: an independent class, or (with [proposal]) what is
/// proposed to a center. [save] returns the refusal, or null when accepted.
class ClassFormDialog extends StatefulWidget {
  const ClassFormDialog({
    required this.options,
    required this.proposal,
    required this.save,
    this.changing = false,
    this.initial = const {},
    super.key,
  });

  final ClassFormOptions options;
  final bool proposal;

  /// A proposal to change a class that exists.
  final bool changing;
  final Map<String, Object?> initial;
  final Future<ServerRefusal?> Function(
    Map<String, Object?> data,
    String? branchId,
  )
  save;

  @override
  State<ClassFormDialog> createState() => _ClassFormDialogState();
}

class _ClassFormDialogState extends State<ClassFormDialog> {
  late final Map<String, Object?> _initial = widget.initial;

  TextEditingController _text(String key) =>
      TextEditingController(text: _initial[key] as String? ?? '');

  late final _title = _text('title');
  late final _description = _text('description');
  late final _group = _text('group_name');
  late final _venue = _text('venue_address');
  late final _platform = _text('online_platform');
  late final _join = _text('join_url');
  late final _payment = _text('payment_instructions');
  late final _starts = _text('starts_on');
  late final _ends = _text('ends_on');
  late final _price = TextEditingController(
    text: _initial['price_piasters'] == null
        ? ''
        : '${(_initial['price_piasters']! as num) / 100}',
  );
  late final _capacity = TextEditingController(
    text: '${_initial['capacity'] ?? ''}',
  );

  late String _hosting = _initial['hosting'] as String? ?? 'private_group';
  late String _delivery = _initial['delivery_mode'] as String? ?? 'in_person';
  late String _unit =
      _initial['price_unit'] as String? ??
      (widget.proposal ? 'per_month' : 'per_session');
  late String? _subject = _initial['subject_id'] as String?;
  late String? _system = _initial['system_id'] as String?;
  late String? _year = _initial['academic_year_id'] as String?;
  late String? _area = _initial['area_id'] as String?;
  late String? _branch = widget.proposal
      ? _initial['branch_id'] as String?
      : null;
  late TrackScope? _scope = TrackScope.fromKey(
    _initial['track_scope'] as String?,
  );
  late final Set<String> _grades = {
    ...?(_initial['grade_ids'] as List<Object?>?)?.cast<String>(),
  };
  late final Set<String> _tracks = {
    ...?(_initial['track_ids'] as List<Object?>?)?.cast<String>(),
  };
  late final List<Map<String, String>> _slots = [
    for (final s in rowsOf(_initial['slots']))
      {'day': '${s['day']}', 'start': '${s['start']}', 'end': '${s['end']}'},
  ];
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (_slots.isEmpty) {
      _slots.add({'day': 'saturday', 'start': '', 'end': ''});
    }
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _description,
      _group,
      _venue,
      _platform,
      _join,
      _payment,
      _starts,
      _ends,
      _price,
      _capacity,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _independent => !widget.proposal;
  bool get _inPerson => _delivery != 'online';
  bool get _online => _delivery != 'in_person';

  Future<void> _save() async {
    final price = double.tryParse(_price.text.trim());
    final capacity = int.tryParse(_capacity.text.trim());
    final problem = widget.options.catalog.problem(
      systemId: _system,
      gradeIds: _grades.toList(),
      scope: _scope,
      trackIds: _tracks.toList(),
      subjectId: _subject,
      yearId: _year,
    );
    if (widget.proposal && _branch == null) {
      setState(() => _error = 'Choose the center branch.');
      return;
    }
    if (problem != null) {
      setState(() => _error = classificationMessage(problem));
      return;
    }
    if (price == null || price < 0) {
      setState(() => _error = 'Enter a price in EGP.');
      return;
    }
    // A class that never had a capacity can be changed without inventing one.
    final keepsNoCapacity =
        widget.changing &&
        widget.initial['capacity'] == null &&
        _capacity.text.trim().isEmpty;
    if (capacity == null && !keepsNoCapacity) {
      setState(() => _error = 'Enter the capacity.');
      return;
    }
    String? optional(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final data = <String, Object?>{
      'hosting': widget.proposal ? 'center' : _hosting,
      'delivery_mode': _delivery,
      'title': optional(_title),
      'description': optional(_description),
      'subject_id': _subject,
      'system_id': _system,
      'grade_ids': _grades.toList(),
      'track_scope': _scope!.key,
      'track_ids': _scope == TrackScope.listed ? _tracks.toList() : <String>[],
      'academic_year_id': _year,
      'price_piasters': (price * 100).round(),
      'price_unit': _unit,
      'capacity': capacity,
      'starts_on': optional(_starts),
      'ends_on': optional(_ends),
      'online_platform': _online ? optional(_platform) : null,
      'slots': [
        for (final s in _slots)
          if (s['start']!.isNotEmpty || s['end']!.isNotEmpty) s,
      ],
      if (_independent) ...{
        'group_name': optional(_group),
        'area_id': _inPerson ? _area : null,
        'venue_address': _inPerson ? optional(_venue) : null,
        'join_url': _online ? optional(_join) : null,
        'payment_instructions': optional(_payment),
      },
    };
    setState(() {
      _busy = true;
      _error = null;
    });
    final refusal = await widget.save(data, _branch);
    if (!mounted) return;
    if (refusal == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _error = independenceMessage(refusal.reason);
      });
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    int lines = 1,
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.s12),
    child: TextField(
      controller: controller,
      maxLines: lines,
      decoration: InputDecoration(labelText: label, hintText: hint),
    ),
  );

  Widget _choice(
    String label,
    String? value,
    Map<String, String> options,
    ValueChanged<String?> onChanged,
  ) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.s12),
    child: DropdownButtonFormField<String>(
      key: ValueKey('$label$value'),
      initialValue: options.containsKey(value) ? value : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final o in options.entries)
          DropdownMenuItem(value: o.key, child: Text(o.value)),
      ],
      onChanged: (v) => setState(() => onChanged(v)),
    ),
  );

  Widget _chips(
    String label,
    List<(String, String)> options,
    Set<String> selected,
  ) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.s12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.appText.caption),
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s4,
          children: [
            for (final (id, name) in options)
              FilterChip(
                label: Text(name),
                selected: selected.contains(id),
                onSelected: (on) =>
                    setState(() => on ? selected.add(id) : selected.remove(id)),
              ),
          ],
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final catalog = widget.options.catalog;
    final system = _system;
    final scopes = system == null || _grades.isEmpty
        ? const <TrackScope>[]
        : catalog.scopesFor(system, _grades);
    if (scopes.length == 1) _scope = scopes.single;
    return AlertDialog(
      title: Text(
        widget.changing
            ? 'Propose a change'
            : widget.proposal
            ? 'Propose a class to a center'
            : 'Independent class',
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.changing
                    ? 'The form shows the class as it is now. Nothing changes '
                          'until the center approves.'
                    : widget.proposal
                    ? 'The center decides. It keeps control of the schedule, '
                          'price, seats and bookings.'
                    : 'Thanawia reviews an independent class before students '
                          'see it. A later change to what students see is '
                          'reviewed again.',
                style: context.appText.bodyMedium,
              ),
              if (widget.proposal)
                _choice(
                  'Center and branch',
                  _branch,
                  widget.options.branches,
                  (v) => _branch = v,
                )
              else
                _choice(
                  'Class type',
                  _hosting,
                  const {
                    'private_group': 'Private group',
                    'online': 'Independent online class',
                  },
                  (v) {
                    _hosting = v!;
                    if (_hosting == 'online') _delivery = 'online';
                  },
                ),
              _choice('Delivery', _delivery, {
                for (final m
                    in _independent && _hosting == 'online'
                        ? const ['online']
                        : const ['in_person', 'online', 'hybrid'])
                  m: deliveryModeLabel(m),
              }, (v) => _delivery = v!),
              _field(_title, 'Class title'),
              _field(_description, 'Description (optional)', lines: 3),
              _choice(
                'Education system',
                _system,
                {for (final s in catalog.systems) s.id: s.name},
                (v) {
                  _system = v;
                  _scope = null;
                  _tracks.clear();
                },
              ),
              _chips('Grades', [
                for (final g in catalog.grades) (g.id, g.name),
              ], _grades),
              if (scopes.contains(TrackScope.all))
                _choice('Tracks', _scope?.key, const {
                  'all': 'All tracks of these grades',
                  'listed': 'Chosen tracks only',
                }, (v) => _scope = TrackScope.fromKey(v)),
              if (system != null && _scope == TrackScope.listed)
                _chips('Choose the tracks', [
                  for (final t in catalog.tracksFor(system, _grades))
                    (t.id, t.name),
                ], _tracks),
              _choice('Subject', _subject, {
                for (final s in catalog.subjects)
                  if (widget.options.subjectIds.contains(s.id)) s.id: s.name,
              }, (v) => _subject = v),
              _choice('Academic year', _year, {
                for (final y in catalog.years) y.id: y.label,
              }, (v) => _year = v),
              _field(_price, 'Price (EGP)'),
              _choice('Price is', _unit, {
                'per_session': 'Per session',
                'per_month': 'Per month',
                if (_independent) 'per_course': 'For the whole course',
              }, (v) => _unit = v!),
              _field(_capacity, 'Capacity (students)'),
              _field(_starts, 'Starts on', hint: 'YYYY-MM-DD'),
              _field(_ends, 'Ends on', hint: 'YYYY-MM-DD'),
              const SizedBox(height: AppSpacing.s12),
              Text('Weekly times (24-hour)', style: context.appText.caption),
              for (final (i, slot) in _slots.indexed)
                Padding(
                  key: ObjectKey(slot),
                  padding: const EdgeInsets.only(top: AppSpacing.s8),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          initialValue: slot['day'],
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Day'),
                          items: [
                            for (final d in _days)
                              DropdownMenuItem(
                                value: d,
                                child: Text(
                                  '${d[0].toUpperCase()}${d.substring(1)}',
                                ),
                              ),
                          ],
                          onChanged: (v) => slot['day'] = v!,
                        ),
                      ),
                      for (final (key, label) in const [
                        ('start', 'From'),
                        ('end', 'To'),
                      ]) ...[
                        const SizedBox(width: AppSpacing.s8),
                        Expanded(
                          child: TextFormField(
                            initialValue: slot[key],
                            decoration: InputDecoration(
                              labelText: label,
                              hintText: 'HH:MM',
                            ),
                            onChanged: (v) => slot[key] = v.trim(),
                          ),
                        ),
                      ],
                      IconButton(
                        tooltip: 'Remove time ${i + 1}',
                        icon: const Icon(Icons.close),
                        onPressed: _slots.length == 1
                            ? null
                            : () => setState(() => _slots.remove(slot)),
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Add a time'),
                  onPressed: () => setState(
                    () =>
                        _slots.add({'day': 'saturday', 'start': '', 'end': ''}),
                  ),
                ),
              ),
              if (_independent && _hosting == 'private_group')
                _field(_group, 'Private group name'),
              if (_independent && _inPerson) ...[
                _choice(
                  'Governorate and area',
                  _area,
                  widget.options.areas,
                  (v) => _area = v,
                ),
                _field(
                  _venue,
                  'Teaching venue (shown to confirmed students only)',
                ),
              ],
              if (_online) _field(_platform, 'Online platform name'),
              if (_independent) ...[
                if (_online)
                  _field(
                    _join,
                    'Joining link (confirmed students only, optional)',
                    hint: 'https://',
                  ),
                _field(
                  _payment,
                  'How students pay you directly (confirmed students only)',
                  lines: 2,
                ),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s12),
                  child: Text(
                    _error!,
                    style: context.appText.bodyMedium.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(widget.proposal ? 'Send to the center' : 'Save draft'),
        ),
      ],
    );
  }
}
