import 'package:flutter/material.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';

import 'package:thanawia_center_dashboard/data/center_management_repository.dart';

// Forms of the Classes and groups page. Each returns the values to save, or
// null when the staff member closed it; the page sends them to the server and
// shows the server's answer (the server validates everything again).

const weekDays = [
  'saturday',
  'sunday',
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
];

final _hhmm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

String dayLabel(String day) => day[0].toUpperCase() + day.substring(1);

String formatDate(DateTime d) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

final class ClassForm {
  const ClassForm({
    required this.teacherId,
    required this.branchId,
    required this.subjectId,
    required this.groupLabel,
    required this.pricePiasters,
    required this.priceUnit,
    required this.gradeIds,
  });

  final String teacherId;
  final String branchId;
  final String subjectId;
  final String? groupLabel;
  final int? pricePiasters;
  final String? priceUnit;
  final List<String> gradeIds;
}

Future<ClassForm?> showClassDialog(
  BuildContext context, {
  required CenterSetup setup,
  ManagedClass? existing,
}) => showDialog<ClassForm>(
  context: context,
  builder: (_) => _ClassDialog(setup: setup, existing: existing),
);

class _ClassDialog extends StatefulWidget {
  const _ClassDialog({required this.setup, this.existing});

  final CenterSetup setup;
  final ManagedClass? existing;

  @override
  State<_ClassDialog> createState() => _ClassDialogState();
}

class _ClassDialogState extends State<_ClassDialog> {
  late String? teacher = widget.existing?.teacherId;
  late String? branch = widget.existing?.branchId;
  late String? subject = widget.existing?.subjectId;
  late final Set<String> grades = {...?widget.existing?.gradeIds};
  late String unit = widget.existing?.priceUnit ?? 'per_session';
  late final label = TextEditingController(
    text: widget.existing?.groupLabel ?? '',
  );
  late final price = TextEditingController(
    text: widget.existing?.pricePiasters == null
        ? ''
        : (widget.existing!.pricePiasters! ~/ 100).toString(),
  );
  String? error;

  @override
  void dispose() {
    label.dispose();
    price.dispose();
    super.dispose();
  }

  void _save() {
    final pounds = int.tryParse(price.text.trim());
    if (teacher == null || branch == null || subject == null) {
      setState(() => error = 'Choose the teacher, the branch and the subject.');
      return;
    }
    if (grades.isEmpty) {
      setState(() => error = 'Choose at least one grade.');
      return;
    }
    if (price.text.trim().isNotEmpty && (pounds == null || pounds < 0)) {
      setState(() => error = 'Enter the price in whole Egyptian pounds.');
      return;
    }
    Navigator.of(context).pop(
      ClassForm(
        teacherId: teacher!,
        branchId: branch!,
        subjectId: subject!,
        groupLabel: label.text.trim().isEmpty ? null : label.text.trim(),
        pricePiasters: pounds == null ? null : pounds * 100,
        priceUnit: pounds == null ? null : unit,
        gradeIds: grades.toList(),
      ),
    );
  }

  DropdownButtonFormField<String> _pick(
    String label,
    String? value,
    List<Option> options,
    ValueChanged<String?> changed,
  ) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final o in options)
        DropdownMenuItem(value: o.id, child: Text(o.name)),
    ],
    onChanged: changed,
  );

  @override
  Widget build(BuildContext context) {
    final s = widget.setup;
    return AlertDialog(
      title: Text(widget.existing == null ? 'New class' : 'Edit class'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (s.teachers.isEmpty)
                Text(
                  'No teacher is assigned to your center yet. Teacher '
                  'assignments are managed under Teachers.',
                  style: context.appText.bodyMedium,
                ),
              _pick(
                'Teacher',
                teacher,
                s.teachers,
                (v) => setState(() => teacher = v),
              ),
              const SizedBox(height: AppSpacing.s12),
              _pick(
                'Subject',
                subject,
                s.subjects,
                (v) => setState(() => subject = v),
              ),
              const SizedBox(height: AppSpacing.s12),
              _pick(
                'Branch',
                branch,
                s.branches,
                (v) => setState(() => branch = v),
              ),
              const SizedBox(height: AppSpacing.s12),
              TextField(
                controller: label,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'Group name (optional)',
                  hintText: 'For example: Revision group',
                ),
              ),
              Text('Grades', style: context.appText.labelLarge),
              Wrap(
                spacing: AppSpacing.s8,
                children: [
                  for (final g in s.grades)
                    FilterChip(
                      label: Text(g.name),
                      selected: grades.contains(g.id),
                      onSelected: (on) => setState(
                        () => on ? grades.add(g.id) : grades.remove(g.id),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.s12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: price,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Price (EGP)',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: unit,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Per'),
                      items: const [
                        DropdownMenuItem(
                          value: 'per_session',
                          child: Text('Session'),
                        ),
                        DropdownMenuItem(
                          value: 'per_month',
                          child: Text('Month'),
                        ),
                      ],
                      onChanged: (v) => setState(() => unit = v ?? unit),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                'New classes are saved as drafts. Students see a class only '
                'after you list it.',
                style: context.appText.caption.copyWith(
                  color: context.appColors.textSecondary,
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: AppSpacing.s8),
                Text(
                  error!,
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
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save class')),
      ],
    );
  }
}

/// Weekly lecture times (Africa/Cairo).
Future<List<WeeklyTime>?> showTimesDialog(
  BuildContext context,
  List<WeeklyTime> current,
) => showDialog<List<WeeklyTime>>(
  context: context,
  builder: (_) => _TimesDialog(current),
);

class _TimesDialog extends StatefulWidget {
  const _TimesDialog(this.current);

  final List<WeeklyTime> current;

  @override
  State<_TimesDialog> createState() => _TimesDialogState();
}

class _TimesDialogState extends State<_TimesDialog> {
  late final rows = [
    for (final t in widget.current)
      (
        day: t.day,
        start: TextEditingController(text: t.start),
        end: TextEditingController(text: t.end),
      ),
  ];
  late final days = [for (final t in widget.current) t.day];
  String? error;

  @override
  void dispose() {
    for (final r in rows) {
      r.start.dispose();
      r.end.dispose();
    }
    super.dispose();
  }

  static final _time = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

  void _save() {
    final out = <WeeklyTime>[];
    for (var i = 0; i < rows.length; i++) {
      final s = rows[i].start.text.trim();
      final e = rows[i].end.text.trim();
      if (!_time.hasMatch(s) || !_time.hasMatch(e) || e.compareTo(s) <= 0) {
        setState(
          () => error =
              'Use 24-hour times like 18:00, and end each lecture after it starts.',
        );
        return;
      }
      out.add(WeeklyTime(days[i], s, e));
    }
    Navigator.of(context).pop(out);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Weekly lecture times'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cairo time, 24-hour clock. New periods use these times. '
                'Lectures already in a period stay as they are; change them '
                'one by one under the period.',
                style: context.appText.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.s12),
              for (var i = 0; i < rows.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: DropdownButtonFormField<String>(
                          initialValue: days[i],
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Day'),
                          items: [
                            for (final d in weekDays)
                              DropdownMenuItem(
                                value: d,
                                child: Text(dayLabel(d)),
                              ),
                          ],
                          onChanged: (v) =>
                              setState(() => days[i] = v ?? days[i]),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: rows[i].start,
                          decoration: const InputDecoration(
                            labelText: 'Starts',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: rows[i].end,
                          decoration: const InputDecoration(labelText: 'Ends'),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove this time',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => setState(() {
                          rows.removeAt(i);
                          days.removeAt(i);
                        }),
                      ),
                    ],
                  ),
                ),
              TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add a lecture time'),
                onPressed: () => setState(() {
                  rows.add((
                    day: 'sunday',
                    start: TextEditingController(text: '18:00'),
                    end: TextEditingController(text: '20:00'),
                  ));
                  days.add('sunday');
                }),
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
        FilledButton(onPressed: _save, child: const Text('Save times')),
      ],
    );
  }
}

final class PeriodForm {
  const PeriodForm(
    this.label,
    this.kind,
    this.startsOn,
    this.endsOn,
    this.opensOn,
    this.pricePiasters,
    this.quota,
    this.open,
  );

  final String label;
  final String kind;
  final DateTime startsOn;
  final DateTime endsOn;
  final DateTime opensOn;
  final int pricePiasters;
  final int quota;
  final bool open;
}

/// A booking period: a month or a course, its dates, price and the seats the
/// center gives Thanawia. An existing period's first and last day are fixed.
Future<PeriodForm?> showPeriodDialog(
  BuildContext context, {
  required DateTime today,
  PeriodRow? existing,
  int? suggestedPricePiasters,
}) => showDialog<PeriodForm>(
  context: context,
  builder: (_) => _PeriodDialog(
    today: today,
    existing: existing,
    suggested: suggestedPricePiasters,
  ),
);

class _PeriodDialog extends StatefulWidget {
  const _PeriodDialog({required this.today, this.existing, this.suggested});

  final DateTime today;
  final PeriodRow? existing;
  final int? suggested;

  @override
  State<_PeriodDialog> createState() => _PeriodDialogState();
}

class _PeriodDialogState extends State<_PeriodDialog> {
  late final first = DateTime(widget.today.year, widget.today.month + 1);
  late DateTime starts = widget.existing?.startsOn ?? first;
  late DateTime ends =
      widget.existing?.endsOn ?? DateTime(first.year, first.month + 1, 0);
  late DateTime opens = widget.existing?.opensOn ?? widget.today;
  late String kind = widget.existing?.kind ?? 'month';
  late bool open = widget.existing?.bookingsOpen ?? true;
  late final label = TextEditingController(text: widget.existing?.label ?? '');
  late final price = TextEditingController(
    text: ((widget.existing?.pricePiasters ?? widget.suggested ?? 0) ~/ 100)
        .toString(),
  );
  late final quota = TextEditingController(
    text: '${widget.existing?.quota ?? 10}',
  );
  String? error;

  @override
  void dispose() {
    label.dispose();
    price.dispose();
    quota.dispose();
    super.dispose();
  }

  Future<void> _pickDate(String which) async {
    final initial = switch (which) {
      'starts' => starts,
      'ends' => ends,
      _ => opens,
    };
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: widget.today.subtract(const Duration(days: 365)),
      lastDate: widget.today.add(const Duration(days: 730)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      switch (which) {
        case 'starts':
          starts = picked;
        case 'ends':
          ends = picked;
        default:
          opens = picked;
      }
    });
  }

  void _save() {
    final p = int.tryParse(price.text.trim());
    final q = int.tryParse(quota.text.trim());
    if (label.text.trim().isEmpty) {
      setState(() => error = 'Name the period, for example "December 2026".');
      return;
    }
    if (p == null || p < 0 || q == null || q < 0) {
      setState(
        () => error = 'Enter the price in whole pounds and the seat quota.',
      );
      return;
    }
    Navigator.of(context).pop(
      PeriodForm(
        label.text.trim(),
        kind,
        starts,
        ends,
        opens,
        p * 100,
        q,
        open,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fixed = widget.existing != null;
    Widget dateRow(
      String text,
      DateTime value,
      String which, {
      bool enabled = true,
    }) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(text),
      subtitle: Text(formatDate(value)),
      trailing: enabled ? const Icon(Icons.edit_calendar_outlined) : null,
      onTap: enabled ? () => _pickDate(which) : null,
    );
    return AlertDialog(
      title: Text(fixed ? 'Edit period' : 'New booking period'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: label,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: AppSpacing.s8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'month', label: Text('Month')),
                  ButtonSegment(value: 'course', label: Text('Course')),
                ],
                selected: {kind},
                onSelectionChanged: (v) => setState(() => kind = v.first),
              ),
              dateRow('First day', starts, 'starts', enabled: !fixed),
              dateRow('Last day', ends, 'ends', enabled: !fixed),
              dateRow('Bookings open on', opens, 'opens'),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: price,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Price for the period (EGP)',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: TextField(
                      controller: quota,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Seats for Thanawia',
                      ),
                    ),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Taking bookings'),
                value: open,
                onChanged: (v) => setState(() => open = v),
              ),
              Text(
                fixed
                    ? 'Saving confirms this seat count today. It cannot go below '
                          'the seats already taken.'
                    : 'One lecture is created for each weekly time between the '
                          'first and last day.',
                style: context.appText.caption.copyWith(
                  color: context.appColors.textSecondary,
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
        FilledButton(onPressed: _save, child: const Text('Save period')),
      ],
    );
  }
}

/// Moves one lecture to a new date and time, or cancels it, with the reason
/// students will see.
Future<({DateTime? date, String? start, String? end, String reason})?>
showSessionChangeDialog(
  BuildContext context, {
  required DateTime date,
  required String start,
  required String end,
  required DateTime today,
}) => showDialog(
  context: context,
  builder: (_) =>
      _SessionDialog(date: date, start: start, end: end, today: today),
);

class _SessionDialog extends StatefulWidget {
  const _SessionDialog({
    required this.date,
    required this.start,
    required this.end,
    required this.today,
  });

  final DateTime date;
  final String start;
  final String end;
  final DateTime today;

  @override
  State<_SessionDialog> createState() => _SessionDialogState();
}

class _SessionDialogState extends State<_SessionDialog> {
  bool cancel = false;
  late DateTime date = widget.date;
  late final start = TextEditingController(text: widget.start);
  late final end = TextEditingController(text: widget.end);
  final reason = TextEditingController();
  String? error;

  @override
  void dispose() {
    start.dispose();
    end.dispose();
    reason.dispose();
    super.dispose();
  }

  void _save() {
    if (reason.text.trim().isEmpty) {
      setState(() => error = 'Write the reason students will see.');
      return;
    }
    final s = start.text.trim();
    final e = end.text.trim();
    if (!cancel &&
        (!_hhmm.hasMatch(s) || !_hhmm.hasMatch(e) || e.compareTo(s) <= 0)) {
      setState(
        () => error =
            'Use 24-hour times like 18:00, and end the lecture after it starts.',
      );
      return;
    }
    Navigator.of(context).pop((
      date: cancel ? null : date,
      start: cancel ? null : start.text.trim(),
      end: cancel ? null : end.text.trim(),
      reason: reason.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Lecture on ${formatDate(widget.date)}, ${widget.start}'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Move it')),
                ButtonSegment(value: true, label: Text('Cancel it')),
              ],
              selected: {cancel},
              onSelectionChanged: (v) => setState(() => cancel = v.first),
            ),
            if (!cancel) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('New date'),
                subtitle: Text(formatDate(date)),
                trailing: const Icon(Icons.edit_calendar_outlined),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: date,
                    firstDate: widget.today,
                    lastDate: widget.today.add(const Duration(days: 400)),
                  );
                  if (picked != null && mounted) setState(() => date = picked);
                },
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: start,
                      decoration: const InputDecoration(labelText: 'Starts'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: TextField(
                      controller: end,
                      decoration: const InputDecoration(labelText: 'Ends'),
                    ),
                  ),
                ],
              ),
            ],
            TextField(
              controller: reason,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: 'Reason for the students',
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
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Keep as it is'),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(cancel ? 'Cancel lecture' : 'Move lecture'),
        ),
      ],
    );
  }
}
