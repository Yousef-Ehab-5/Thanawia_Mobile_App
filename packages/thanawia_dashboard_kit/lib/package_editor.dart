import 'dart:async';

import 'package:flutter/material.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia_dashboard_kit/package_data.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';

/// Opens the booking package editor (migration 55) for one class and saves
/// through the server, which counts the lectures and works out the price.
/// Returns true when something was saved.
///
/// * [independent]: a teacher's own class (seats are the class's capacity) or a
///   center's class (the editor also sets the seats per lecture).
/// * [existingId]: a package to change; its type is fixed, and the price and
///   dates are locked when the server says students hold seats.
Future<bool> showPackageEditor(
  BuildContext context, {
  required ServerCall call,
  required String offeringId,
  required bool independent,
  required DateTime today,
  String? existingId,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _PackageEditor(
        call: call,
        offeringId: offeringId,
        independent: independent,
        today: today,
        existingId: existingId,
      ),
    ) ??
    false;

class _PackageEditor extends StatefulWidget {
  const _PackageEditor({
    required this.call,
    required this.offeringId,
    required this.independent,
    required this.today,
    this.existingId,
  });

  final ServerCall call;
  final String offeringId;
  final bool independent;
  final DateTime today;
  final String? existingId;

  @override
  State<_PackageEditor> createState() => _PackageEditorState();
}

class _PackageEditorState extends State<_PackageEditor> {
  PackageSetup? _setup;
  String? _loadError;

  late PackageKind _kind;
  late PricingModel _model;
  late DateTime _starts;
  late DateTime _ends;
  late DateTime _opens;
  DateTime? _closes;
  String? _yearId;
  bool _open = true;
  final _label = TextEditingController();
  final _sessionPrice = TextEditingController();
  final _fixedPrice = TextEditingController();
  final _capacity = TextEditingController();

  PackagePreview? _preview;
  String? _previewProblem;
  bool _previewing = false;
  String? _saveError;
  bool _saving = false;
  Timer? _debounce;
  int _previewRun = 0;

  /// The package being changed, once the server has said what it is.
  PackageInfo? _existing;

  bool get _editing => widget.existingId != null;
  bool get _priceLocked => _existing?.priceLocked ?? false;
  bool get _datesLocked => _existing?.datesLocked ?? false;

  @override
  void initState() {
    super.initState();
    final t = widget.today;
    final nextMonth = DateTime(t.year, t.month + 1);
    _kind = PackageKind.month;
    _model = PricingModel.calculated;
    _starts = nextMonth;
    _ends = DateTime(nextMonth.year, nextMonth.month + 1, 0);
    _opens = t;
    unawaited(_load());
  }

  /// Takes the values of the package being changed.
  void _adopt(PackageInfo e) {
    _existing = e;
    _kind = e.kind;
    _model = e.pricingModel;
    _starts = e.startsOn;
    _ends = e.endsOn;
    _opens = e.opensOn;
    _closes = e.closesOn;
    _yearId = e.academicYearId;
    _open = e.bookingsOpen;
    _label.text = e.label;
    _sessionPrice.text = e.sessionPricePiasters == null
        ? ''
        : _pounds(e.sessionPricePiasters!);
    _fixedPrice.text = e.pricingModel == PricingModel.fixed
        ? _pounds(e.pricePiasters)
        : '';
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _label.dispose();
    _sessionPrice.dispose();
    _fixedPrice.dispose();
    _capacity.dispose();
    super.dispose();
  }

  static String _pounds(int piasters) =>
      piasters % 100 == 0 ? '${piasters ~/ 100}' : (piasters / 100).toString();

  Future<void> _load() async {
    try {
      final setup = await loadPackageSetup(widget.call, widget.offeringId);
      if (!mounted) return;
      final wanted = widget.existingId;
      final found = wanted == null
          ? null
          : setup.packages.where((p) => p.id == wanted).firstOrNull;
      if (wanted != null && found == null) {
        setState(() => _loadError = packageMessage('not_found'));
        return;
      }
      setState(() {
        if (found != null) _adopt(found);
        _setup = setup;
        _capacity.text = '${setup.capacity == 0 ? 10 : setup.capacity}';
        if (!_editing && _sessionPrice.text.isEmpty) {
          final rate = setup.classRatePiasters;
          if (rate != null) _sessionPrice.text = _pounds(rate);
        }
        _yearId ??= _currentYear(setup)?.id;
      });
      _refreshPreview();
    } on ServerRefusal catch (r) {
      if (mounted) {
        setState(() => _loadError = packageMessage(r.reason, r.data));
      }
    }
  }

  PackageYear? _currentYear(PackageSetup setup) {
    for (final y in setup.years) {
      if (!widget.today.isBefore(y.startsOn) &&
          !widget.today.isAfter(y.endsOn)) {
        return y;
      }
    }
    return setup.years.isEmpty ? null : setup.years.last;
  }

  PackageDraft? _draft() {
    final session = parsePounds(_sessionPrice.text);
    final fixed = parsePounds(_fixedPrice.text);
    final seats = int.tryParse(_capacity.text.trim());
    return PackageDraft(
      kind: _kind,
      label: _kind == PackageKind.lecture ? '' : _label.text.trim(),
      startsOn: _starts,
      endsOn: _kind == PackageKind.lecture && _ends.isBefore(_starts)
          ? _starts
          : _ends,
      opensOn: _opens,
      closesOn: _closes,
      pricingModel: _model,
      sessionPricePiasters: session,
      pricePiasters: fixed,
      capacity: seats,
      bookingsOpen: _open,
      academicYearId: _yearId,
    );
  }

  /// Asks the server what this would be, a moment after the last change.
  void _refreshPreview() {
    _debounce?.cancel();
    setState(() {
      _previewing = true;
      _saveError = null;
    });
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final run = ++_previewRun;
      final draft = _draft();
      PackagePreview? preview;
      String? problem;
      if (draft == null) {
        problem = 'Fill in the details to see the price.';
      } else if (_model == PricingModel.calculated &&
          draft.sessionPricePiasters == null) {
        problem = 'Enter the price of one session to see the total.';
      } else if (_model == PricingModel.fixed && draft.pricePiasters == null) {
        problem = 'Enter the fixed package price.';
      } else {
        try {
          preview = await previewPackage(widget.call, widget.offeringId, draft);
        } on ServerRefusal catch (r) {
          problem = packageMessage(r.reason, r.data);
        }
      }
      if (!mounted || run != _previewRun) return;
      setState(() {
        _preview = preview;
        _previewProblem = problem;
        _previewing = false;
      });
    });
  }

  Future<void> _pick(String which) async {
    final initial = switch (which) {
      'starts' => _starts,
      'ends' => _ends,
      'opens' => _opens,
      _ => _closes ?? _starts,
    };
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: initial.isBefore(widget.today) ? initial : widget.today,
      lastDate: widget.today.add(const Duration(days: 800)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      switch (which) {
        case 'starts':
          _starts = picked;
          if (_ends.isBefore(_starts)) _ends = _starts;
          if (_opens.isAfter(_starts)) _opens = widget.today;
        case 'ends':
          _ends = picked;
        case 'opens':
          _opens = picked;
        default:
          _closes = picked;
      }
    });
    _refreshPreview();
  }

  void _setKind(PackageKind kind) {
    final setup = _setup;
    setState(() {
      _kind = kind;
      if (kind.needsAcademicYear && setup != null) {
        final year = setup.years
            .where((y) => y.id == _yearId)
            .followedBy(setup.years.take(1))
            .firstOrNull;
        if (year != null) {
          _yearId = year.id;
          final from = widget.today.isAfter(year.startsOn)
              ? widget.today.add(const Duration(days: 1))
              : year.startsOn;
          if (!_editing) {
            _starts = from;
            _ends = year.endsOn;
          }
        }
      } else if (!_editing) {
        final nextMonth = DateTime(widget.today.year, widget.today.month + 1);
        _starts = nextMonth;
        _ends = kind == PackageKind.lecture
            ? nextMonth.add(const Duration(days: 6))
            : DateTime(nextMonth.year, nextMonth.month + 1, 0);
      }
      if (kind == PackageKind.month && _label.text.isEmpty) {
        _label.text = _monthLabel(_starts);
      }
    });
    _refreshPreview();
  }

  static String _monthLabel(DateTime d) {
    const names = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${names[d.month - 1]} ${d.year}';
  }

  Future<void> _save() async {
    final draft = _draft();
    if (draft == null || _preview == null) return;
    if (draft.kind != PackageKind.lecture && draft.label.isEmpty) {
      setState(() => _saveError = 'Name the package, for example "December".');
      return;
    }
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await savePackage(
        widget.call,
        offeringId: widget.offeringId,
        independent: widget.independent,
        draft: draft,
        periodId: widget.existingId,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ServerRefusal catch (r) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = packageMessage(r.reason, r.data);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final setup = _setup;
    return AlertDialog(
      title: Text(_editing ? 'Edit booking package' : 'New booking package'),
      content: SizedBox(
        width: 560,
        child: _loadError != null
            ? Text(_loadError!)
            : setup == null
            ? const Padding(
                padding: EdgeInsets.all(AppSpacing.s24),
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(child: _form(context, setup)),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving || _preview == null || _previewing ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save package'),
        ),
      ],
    );
  }

  Widget _form(BuildContext context, PackageSetup setup) {
    final muted = context.appText.caption.copyWith(
      color: context.appColors.textSecondary,
    );
    Widget dateRow(
      String text,
      DateTime? value,
      String which, {
      bool enabled = true,
    }) => ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(text),
      subtitle: Text(
        value == null ? 'Not set: the first lecture' : packageDate(value),
      ),
      trailing: enabled ? const Icon(Icons.edit_calendar_outlined) : null,
      onTap: enabled ? () => unawaited(_pick(which)) : null,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Booking type', style: context.appText.labelLarge),
        const SizedBox(height: AppSpacing.s8),
        SegmentedButton<PackageKind>(
          segments: [
            for (final k in PackageKind.values)
              ButtonSegment(
                value: k,
                label: Text(k.label.replaceAll(' package', '')),
              ),
          ],
          selected: {_kind},
          showSelectedIcon: false,
          onSelectionChanged: _editing || _datesLocked
              ? null
              : (v) => _setKind(v.first),
        ),
        const SizedBox(height: AppSpacing.s4),
        Text(switch (_kind) {
          PackageKind.lecture =>
            'One package is created for each lecture between the two dates. '
                'Students book a lecture on its own.',
          PackageKind.month =>
            'The lectures of one month, as many as the weekly times give. '
                'Never assumed to be four.',
          PackageKind.term =>
            'All lectures of a full academic term, with explicit dates inside '
                'the academic year.',
          PackageKind.year =>
            'All lectures of the full academic year, with explicit dates '
                'inside it.',
        }, style: muted),
        if (_kind != PackageKind.lecture) ...[
          const SizedBox(height: AppSpacing.s12),
          TextField(
            controller: _label,
            maxLength: 80,
            onChanged: (_) => _refreshPreview(),
            decoration: const InputDecoration(
              labelText: 'Name',
              helperText: 'Students see this, for example "December 2026".',
            ),
          ),
        ],
        if (_kind.needsAcademicYear) ...[
          const SizedBox(height: AppSpacing.s8),
          DropdownButtonFormField<String>(
            initialValue: setup.years.any((y) => y.id == _yearId)
                ? _yearId
                : null,
            decoration: const InputDecoration(labelText: 'Academic year'),
            items: [
              for (final y in setup.years)
                DropdownMenuItem(
                  value: y.id,
                  child: Text(
                    '${y.label} (${packageDate(y.startsOn)} to ${packageDate(y.endsOn)})',
                  ),
                ),
            ],
            onChanged: _datesLocked
                ? null
                : (v) {
                    setState(() => _yearId = v);
                    _refreshPreview();
                  },
          ),
        ],
        const SizedBox(height: AppSpacing.s8),
        dateRow(
          _kind == PackageKind.lecture ? 'First lecture date' : 'First day',
          _starts,
          'starts',
          enabled: !_datesLocked,
        ),
        dateRow(
          _kind == PackageKind.lecture ? 'Last lecture date' : 'Last day',
          _ends,
          'ends',
          enabled: !_datesLocked,
        ),
        dateRow('Booking opens on', _opens, 'opens'),
        Row(
          children: [
            Expanded(
              child: dateRow('Booking closes on (optional)', _closes, 'closes'),
            ),
            if (_closes != null)
              TextButton(
                onPressed: () {
                  setState(() => _closes = null);
                  _refreshPreview();
                },
                child: const Text('Clear'),
              ),
          ],
        ),
        if (_datesLocked)
          Text(
            'The dates are fixed: students hold seats here or lectures have '
            'history.',
            style: muted,
          ),
        const Divider(height: AppSpacing.s24),
        Text('Price', style: context.appText.labelLarge),
        const SizedBox(height: AppSpacing.s8),
        SegmentedButton<PricingModel>(
          segments: [
            for (final m in PricingModel.values)
              ButtonSegment(value: m, label: Text(m.label)),
          ],
          selected: {_model},
          showSelectedIcon: false,
          onSelectionChanged: _priceLocked
              ? null
              : (v) {
                  setState(() => _model = v.first);
                  _refreshPreview();
                },
        ),
        const SizedBox(height: AppSpacing.s4),
        Text(
          _model == PricingModel.calculated
              ? 'The total is the session price times the lectures actually '
                    'included. The server works it out.'
              : 'You set the total yourself. It is never worked out from a '
                    'standard number of lectures.',
          style: muted,
        ),
        const SizedBox(height: AppSpacing.s8),
        TextField(
          controller: _sessionPrice,
          enabled: !_priceLocked,
          keyboardType: TextInputType.number,
          onChanged: (_) => _refreshPreview(),
          decoration: InputDecoration(
            labelText: _model == PricingModel.calculated
                ? 'Price of one session (EGP)'
                : 'Price of one session, to show the saving (EGP, optional)',
            helperText: setup.classRatePiasters == null
                ? null
                : 'The class rate is ${egp(setup.classRatePiasters!)} per session.',
          ),
        ),
        if (_model == PricingModel.fixed) ...[
          const SizedBox(height: AppSpacing.s8),
          TextField(
            controller: _fixedPrice,
            enabled: !_priceLocked,
            keyboardType: TextInputType.number,
            onChanged: (_) => _refreshPreview(),
            decoration: const InputDecoration(labelText: 'Package price (EGP)'),
          ),
        ],
        if (_priceLocked)
          Text(
            'The price is fixed: a student holds a seat or has paid.',
            style: muted,
          ),
        const Divider(height: AppSpacing.s24),
        if (!widget.independent) ...[
          TextField(
            controller: _capacity,
            keyboardType: TextInputType.number,
            onChanged: (_) => _refreshPreview(),
            decoration: InputDecoration(
              labelText: 'Seats at each lecture',
              helperText: setup.capacityFloor > 0
                  ? 'Shared by every package of this class. Not fewer than '
                        '${setup.capacityFloor} (already taken at one lecture).'
                  : 'Shared by every package of this class.',
            ),
          ),
        ] else
          Text(
            'Seats at each lecture: ${setup.capacity} (the class capacity, set '
            'with the class). Shared by every package.',
            style: muted,
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Package available for booking'),
          subtitle: const Text(
            'Switch off to stop new requests for this package only.',
          ),
          value: _open,
          onChanged: (v) {
            setState(() => _open = v);
            _refreshPreview();
          },
        ),
        const Divider(height: AppSpacing.s24),
        _previewCard(context),
        if (_saveError != null) ...[
          const SizedBox(height: AppSpacing.s8),
          Text(
            _saveError!,
            style: context.appText.bodyMedium.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        ],
      ],
    );
  }

  /// What the organizer is about to publish, as students will be charged.
  Widget _previewCard(BuildContext context) {
    final p = _preview;
    final style = context.appText;
    if (_previewing && p == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (p == null) {
      return Text(
        _previewProblem ?? 'Fill in the details to see the price.',
        style: style.bodyMedium.copyWith(
          color: _previewProblem == null
              ? context.appColors.textSecondary
              : Theme.of(context).colorScheme.error,
        ),
      );
    }
    final notice = p.rateNotice;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _kind == PackageKind.lecture
                  ? '${p.packages} single sessions, ${egp(p.totalPiasters)} each'
                  : 'Total ${egp(p.totalPiasters)} for ${p.sessionCount} '
                        '${p.sessionCount == 1 ? 'lecture' : 'lectures'}',
              style: style.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(p.pricingLine, style: style.bodyMedium),
            if (p.discountPiasters > 0)
              Text(
                'Students save ${egp(p.discountPiasters)} compared with '
                'booking the lectures one by one.',
                style: style.bodyMedium,
              ),
            if (notice != null) ...[
              const SizedBox(height: AppSpacing.s4),
              Text(
                notice,
                style: style.bodyMedium.copyWith(
                  color: Theme.of(context).colorScheme.tertiary,
                ),
              ),
            ],
            if (_previewProblem != null)
              Text(
                _previewProblem!,
                style: style.bodyMedium.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(
                'Included lectures (${p.sessionCount})',
                style: style.labelLarge,
              ),
              children: [
                for (final l in p.lectures)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(l.text, style: style.bodyMedium),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
