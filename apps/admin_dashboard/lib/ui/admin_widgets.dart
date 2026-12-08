import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

import 'package:thanawia_admin_dashboard/data/admin_account_repository.dart';
import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/data/admin_repository.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_dashboard_kit/centered_panel.dart';
import 'package:thanawia_dashboard_kit/load_failure.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// Loading, error (Try again) and data states of a server read. While a read
/// runs again, the last answer stays on screen. A refusal ("not found")
/// checks the account's access again: it may have been revoked.
class AsyncBody<T> extends ConsumerWidget {
  const AsyncBody({
    required this.value,
    required this.what,
    required this.builder,
    super.key,
  });

  final AsyncValue<T> value;

  /// "the students": used in "We couldn't load the students".
  final String what;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = value;
    if (v.hasValue) return builder(v.requireValue);
    if (v.hasError) return CenteredPanel(child: _ErrorView(v.error, what));
    return const Center(child: CircularProgressIndicator());
  }
}

class _ErrorView extends ConsumerWidget {
  const _ErrorView(this.error, this.what);

  final Object? error;
  final String what;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = error;
    final offline = e is LoadFailure && e.offline;
    final refused = e is LoadFailure && e.failure is NotFoundFailure;
    return AppStateView(
      icon: offline ? Icons.cloud_off_outlined : Icons.error_outline,
      title: offline ? 'You\'re offline' : 'We couldn\'t load $what',
      message: refused
          ? adminMessage('not_found')
          : 'Check your connection and try again.',
      actionLabel: 'Try again',
      onAction: () {
        if (refused) ref.invalidate(adminAccessProvider);
        ref.read(refreshTickProvider.notifier).refresh();
      },
    );
  }
}

/// The states of a read as page children (controls stay on screen).
List<Widget> inlineAsync<T>({
  required AsyncValue<T> value,
  required String what,
  required List<Widget> Function(T data) builder,
  bool record = false,
}) {
  // A record that has since been removed or hidden is not shown from memory.
  final error = value.error;
  final gone =
      record && error is LoadFailure && error.failure is NotFoundFailure;
  if (value.hasValue && !gone) return builder(value.requireValue);
  if (gone) {
    return const [
      AppStateView(
        icon: Icons.search_off_outlined,
        title: 'No longer available',
        message:
            'This record was removed, hidden or is not open to you. Close '
            'this window to return to the list.',
      ),
    ];
  }
  if (value.hasError) return [_ErrorView(value.error, what)];
  return const [
    Padding(
      padding: EdgeInsets.all(AppSpacing.s32),
      child: Center(child: CircularProgressIndicator()),
    ),
  ];
}

/// A quiet empty state inside a page.
class EmptyNote extends StatelessWidget {
  const EmptyNote({
    required this.icon,
    required this.title,
    this.message,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.s32),
    child: AppStateView(icon: icon, title: title, message: message ?? ''),
  );
}

/// A figure with its label and definition, read as one phrase.
class StatTile extends StatelessWidget {
  const StatTile({
    required this.icon,
    required this.value,
    required this.label,
    this.note,
    this.width = 250,
    super.key,
  });

  final IconData icon;
  final String value;
  final String label;
  final String? note;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Semantics(
        container: true,
        label: '$label: $value${note == null ? '' : '. $note'}',
        excludeSemantics: true,
        child: AppCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // A long figure (an amount of money) shrinks to fit.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(value, style: context.appText.display),
                    ),
                    Text(label, style: context.appText.bodyMedium),
                    if (note != null)
                      Text(
                        note!,
                        style: context.appText.caption.copyWith(
                          color: context.appColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Figures of one [Metric] group.
class MetricTiles extends StatelessWidget {
  const MetricTiles({required this.metrics, required this.items, super.key});

  final Metrics metrics;
  final List<(Metric, IconData)> items;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.s12,
    runSpacing: AppSpacing.s12,
    children: [
      for (final (m, icon) in items)
        StatTile(
          icon: icon,
          value: '${metrics.of(m)}',
          label: m.label,
          note: m.definition,
        ),
    ],
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {this.trailing, super.key});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.s24, bottom: AppSpacing.s8),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text, style: context.appText.titleMedium),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// A short status word on a soft background.
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {this.tone = PillTone.neutral, super.key});

  final String label;
  final PillTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (tone) {
      PillTone.good => (colors.successSoft, colors.success),
      PillTone.warn => (colors.warningSoft, colors.warning),
      PillTone.bad => (colors.errorSoft, scheme.error),
      PillTone.info => (colors.primarySoft, scheme.primary),
      PillTone.neutral => (colors.surfaceMuted, colors.textSecondary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: context.appText.caption.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

enum PillTone { good, warn, bad, info, neutral }

PillTone listingTone(String status) => switch (status) {
  'published' => PillTone.good,
  'draft' => PillTone.neutral,
  _ => PillTone.warn,
};

PillTone verificationTone(String status) => switch (status) {
  'verified' => PillTone.good,
  'rejected' => PillTone.bad,
  _ => PillTone.warn,
};

PillTone outcomeTone(String status) => switch (status) {
  'confirmed' || 'accepted' || 'active' => PillTone.good,
  'pending' => PillTone.info,
  'rejected' || 'revoked' => PillTone.bad,
  _ => PillTone.neutral,
};

/// Search box, filters and the result count of a list.
class ListToolbar extends ConsumerStatefulWidget {
  const ListToolbar({
    required this.list,
    this.searchHint,
    this.filters = const [],
    this.extra,
    super.key,
  });

  final AdminList list;

  /// Null: the list has no search.
  final String? searchHint;
  final List<(String, String)> filters;
  final Widget? extra;

  @override
  ConsumerState<ListToolbar> createState() => _ListToolbarState();
}

class _ListToolbarState extends ConsumerState<ListToolbar> {
  late final TextEditingController _search = TextEditingController(
    text: ref.read(listQueryProvider(widget.list)).search,
  );

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(listQueryProvider(widget.list));
    final notifier = ref.read(listQueryProvider(widget.list).notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.s12,
          runSpacing: AppSpacing.s8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (widget.searchHint != null)
              SizedBox(
                width: 360,
                child: TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    labelText: 'Search',
                    hintText: widget.searchHint,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: query.search.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear the search',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _search.clear();
                              notifier.search('');
                            },
                          ),
                  ),
                  textInputAction: TextInputAction.search,
                  onSubmitted: notifier.search,
                ),
              ),
            ?widget.extra,
          ],
        ),
        if (widget.filters.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s12),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              for (final (value, label) in widget.filters)
                ChoiceChip(
                  label: Text(label),
                  selected: query.filter == value,
                  onSelected: (_) => notifier.filter(value),
                ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.s12),
      ],
    );
  }
}

/// "26–50 of 112" with previous and next.
class Pager extends ConsumerWidget {
  const Pager({required this.list, required this.total, super.key});

  final AdminList list;
  final int total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offset = ref.watch(listQueryProvider(list)).offset;
    final notifier = ref.read(listQueryProvider(list).notifier);
    if (total <= pageSize && offset == 0) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.s8),
        child: Text(
          total == 1 ? '1 result' : '$total results',
          style: context.appText.caption.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
      );
    }
    final last = (offset + pageSize).clamp(0, total);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s8),
      child: Row(
        children: [
          Text(
            total == 0 ? 'No results' : '${offset + 1}–$last of $total',
            style: context.appText.bodyMedium,
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Previous page',
            icon: const Icon(Icons.chevron_left),
            onPressed: offset == 0
                ? null
                : () => notifier.page(offset - pageSize),
          ),
          IconButton(
            tooltip: 'Next page',
            icon: const Icon(Icons.chevron_right),
            onPressed: last >= total
                ? null
                : () => notifier.page(offset + pageSize),
          ),
        ],
      ),
    );
  }
}

/// A row of a list: a title line, a details line and pills, tappable.
class ListRow extends StatelessWidget {
  const ListRow({
    required this.title,
    this.subtitle,
    this.pills = const [],
    this.leading,
    this.trailing,
    this.onTap,
    super.key,
  });

  final String title;
  final String? subtitle;
  final List<Widget> pills;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.s8),
      elevation: 0,
      color: context.appColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.appColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s16),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: AppSpacing.s12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.s8,
                      runSpacing: AppSpacing.s4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(title, style: context.appText.labelLarge),
                        ...pills,
                      ],
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        subtitle!,
                        style: context.appText.bodyMedium.copyWith(
                          color: context.appColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              ?trailing,
              if (onTap != null) const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

/// Facts of a record as labelled values.
class FactWrap extends StatelessWidget {
  const FactWrap(this.facts, {super.key});

  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.s24,
    runSpacing: AppSpacing.s12,
    children: [
      for (final (label, value) in facts)
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 140, maxWidth: 320),
          child: LabeledValue(label, value),
        ),
    ],
  );
}

/// Confirmed and held seats of a period against its quota.
class FillBar extends StatelessWidget {
  const FillBar({
    required this.quota,
    required this.confirmed,
    required this.held,
    super.key,
  });

  final int quota;
  final int confirmed;
  final int held;

  @override
  Widget build(BuildContext context) {
    final total = quota <= 0 ? 1 : quota;
    final c = (confirmed / total).clamp(0.0, 1.0);
    final h = ((confirmed + held) / total).clamp(0.0, 1.0);
    final colors = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 8,
        child: Stack(
          children: [
            Container(color: context.appColors.surfaceMuted),
            FractionallySizedBox(
              widthFactor: h,
              child: Container(color: colors.primary.withValues(alpha: 0.35)),
            ),
            FractionallySizedBox(
              widthFactor: c,
              child: Container(color: colors.primary),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows the outcome of a change under the page.
void showResult(BuildContext context, ActionResult result) =>
    showDecisionMessage(context, ok: result.ok, message: result.message);

/// A large dialog for the details of a record (full screen on a phone).
class DetailDialog extends StatelessWidget {
  const DetailDialog({required this.title, required this.child, super.key});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).width < 720;
    return Dialog(
      insetPadding: phone
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: phone ? double.infinity : 880),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(title, style: context.appText.titleLarge),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.s24),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks for a reason (recorded in the audit log). Null when canceled.
Future<String?> askReason(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  int minLength = 3,
  bool destructive = false,
}) => showDialog<String>(
  context: context,
  builder: (_) => _ReasonDialog(
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    minLength: minLength,
    destructive: destructive,
  ),
);

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.minLength,
    required this.destructive,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final int minLength;
  final bool destructive;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _reason.text.trim();
    if (text.length < widget.minLength) {
      setState(
        () => _error =
            'Write a reason of at least ${widget.minLength} characters.',
      );
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.message, style: context.appText.bodyMedium),
            const SizedBox(height: AppSpacing.s12),
            TextField(
              controller: _reason,
              autofocus: true,
              maxLength: 500,
              maxLines: 3,
              minLines: 2,
              decoration: InputDecoration(
                labelText: 'Reason (recorded in the audit log)',
                errorText: _error,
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
        FilledButton(
          style: widget.destructive
              ? FilledButton.styleFrom(backgroundColor: error)
              : null,
          onPressed: _submit,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// A yes/no question. True when confirmed.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(width: 460, child: Text(message)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    ) ??
    false;

/// Shows a new invitation's code once, with a copy button.
Future<void> showInvitationCode(
  BuildContext context, {
  required NewInvitation invitation,
  required String who,
  required String expires,
}) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('Give this code to the person'),
    content: SizedBox(
      width: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'It is shown only now and works once, only for $who, until '
            '$expires. Thanawia does not send invitation emails yet: give the '
            'code to the person yourself, privately.',
            style: context.appText.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.s16),
          SelectableText(
            invitation.code,
            style: context.appText.titleLarge.copyWith(letterSpacing: 1.5),
          ),
        ],
      ),
    ),
    actions: [
      TextButton.icon(
        icon: const Icon(Icons.copy),
        label: const Text('Copy'),
        onPressed: () =>
            unawaited(Clipboard.setData(ClipboardData(text: invitation.code))),
      ),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Done'),
      ),
    ],
  ),
);

/// A note shown to administrator staff where a change is for platform
/// owners only (the server refuses it anyway).
class OwnerOnlyNote extends StatelessWidget {
  const OwnerOnlyNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      AppMessageBanner(message: text, tone: AppBannerTone.info);
}

/// One text field of [askFields].
final class FieldSpec {
  const FieldSpec(
    this.label, {
    this.initial = '',
    this.hint,
    this.maxLines = 1,
    this.maxLength,
    this.required = true,
    this.choices,
  });

  final String label;
  final String initial;
  final String? hint;
  final int maxLines;
  final int? maxLength;
  final bool required;

  /// When set, the field is a list to choose from; the value is the item's.
  final List<DropdownMenuItem<String>>? choices;
}

/// A small form in a dialog; the trimmed values, or null when canceled.
/// [checkbox] adds one yes/no choice, returned last as "yes" or "no".
Future<List<String>?> askFields(
  BuildContext context, {
  required String title,
  required List<FieldSpec> fields,
  required String confirmLabel,
  String? message,
  String? checkbox,
}) => showDialog<List<String>>(
  context: context,
  builder: (_) => _FieldsDialog(
    title: title,
    fields: fields,
    confirmLabel: confirmLabel,
    message: message,
    checkbox: checkbox,
  ),
);

class _FieldsDialog extends StatefulWidget {
  const _FieldsDialog({
    required this.title,
    required this.fields,
    required this.confirmLabel,
    this.message,
    this.checkbox,
  });

  final String title;
  final List<FieldSpec> fields;
  final String confirmLabel;
  final String? message;
  final String? checkbox;

  @override
  State<_FieldsDialog> createState() => _FieldsDialogState();
}

class _FieldsDialogState extends State<_FieldsDialog> {
  late final List<TextEditingController> _c = [
    for (final f in widget.fields) TextEditingController(text: f.initial),
  ];
  bool _checked = false;
  String? _error;

  @override
  void dispose() {
    for (final c in _c) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    for (var i = 0; i < widget.fields.length; i++) {
      if (widget.fields[i].required && _c[i].text.trim().isEmpty) {
        setState(() => _error = 'Fill in "${widget.fields[i].label}".');
        return;
      }
    }
    Navigator.of(context).pop([
      for (final c in _c) c.text.trim(),
      if (widget.checkbox != null) _checked ? 'yes' : 'no',
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.message != null) ...[
                Text(widget.message!, style: context.appText.bodyMedium),
                const SizedBox(height: AppSpacing.s12),
              ],
              for (var i = 0; i < widget.fields.length; i++) ...[
                if (widget.fields[i].choices case final choices?)
                  DropdownButtonFormField<String>(
                    initialValue: _c[i].text,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: widget.fields[i].label,
                    ),
                    items: choices,
                    onChanged: (v) => _c[i].text = v ?? '',
                  )
                else
                  TextField(
                    controller: _c[i],
                    autofocus: i == 0,
                    maxLines: widget.fields[i].maxLines,
                    maxLength: widget.fields[i].maxLength,
                    decoration: InputDecoration(
                      labelText: widget.fields[i].label,
                      hintText: widget.fields[i].hint,
                    ),
                  ),
                const SizedBox(height: AppSpacing.s8),
              ],
              if (widget.checkbox != null)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _checked,
                  onChanged: (v) => setState(() => _checked = v ?? false),
                  title: Text(widget.checkbox!),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              if (_error != null)
                Text(
                  _error!,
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
        FilledButton(onPressed: _submit, child: Text(widget.confirmLabel)),
      ],
    );
  }
}

/// Runs a change and shows its outcome.
Future<ActionResult> runAndShow(
  BuildContext context,
  Future<ActionResult> change,
) async {
  final r = await change;
  if (context.mounted) showResult(context, r);
  return r;
}
