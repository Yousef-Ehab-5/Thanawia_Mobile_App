import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_admin_dashboard/ui/server_actions.dart';
import 'package:thanawia_dashboard_kit/independence_words.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';

/// The platform-wide switch for real bookings, for a platform owner with
/// two-step verification only (the server enforces both and keeps the history).
/// It opens no class and no annual registration by itself.
class BookingSettingsPage extends ConsumerWidget {
  const BookingSettingsPage({super.key});

  static const confirmationWords = 'OPEN REAL BOOKINGS';

  @override
  Widget build(BuildContext context, WidgetRef ref) => PageBody(
    children: [
      ServerPanel(
        query: const ServerQuery('admin_booking_settings'),
        message: independenceMessage,
        builder: (context, data) => _body(context, ref, data),
      ),
    ],
  );

  Widget _body(BuildContext context, WidgetRef ref, Map<String, Object?> d) {
    final on = d['enabled'] == true;
    final classes = rowsOf(d['would_open']);
    final centers = [
      for (final c in d['registration_centers'] as List<Object?>? ?? const [])
        '$c',
    ];
    final history = rowsOf(d['history']);
    final text = context.appText.bodyMedium;
    final classLines = classes
        .map(
          (c) =>
              '• ${c['title']} · ${c['teacher']}'
              '${c['center'] == null ? '' : ' · ${c['center']}'}',
        )
        .join('\n');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Real bookings, whole platform'),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StatusPill(
                on ? 'Switched on' : 'Switched off',
                tone: on ? PillTone.warn : PillTone.neutral,
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                'This is the master switch. It opens no class by itself: each '
                'class still needs its conditions and your own “Open booking” '
                '(Classes › Booking management). While it is off, no real class '
                'takes or confirms a request.',
                style: text,
              ),
              const SizedBox(height: AppSpacing.s12),
              Align(
                alignment: Alignment.centerLeft,
                child: on
                    ? OutlinedButton(
                        onPressed: () => unawaited(_switchOff(context, ref, d)),
                        child: const Text('Switch real bookings off'),
                      )
                    : FilledButton(
                        onPressed: () => unawaited(_switchOn(context, ref)),
                        child: const Text('Switch real bookings on'),
                      ),
              ),
            ],
          ),
        ),
        if (d['environment'] != 'production') ...[
          const SizedBox(height: AppSpacing.s12),
          const AppMessageBanner(
            message:
                'This is the development project, not production. With the '
                'switch on, real students can send requests and their details '
                'are stored here.',
            tone: AppBannerTone.info,
          ),
        ],
        const SectionTitle('What the switch affects now'),
        Text(
          classes.isEmpty
              ? 'No class would take requests yet: none is both opened by you '
                    'and set to take requests by its organizer.'
              : 'Classes that take requests while it is on:\n$classLines',
          style: text,
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          '${d['waiting_requests'] ?? 0} real requests waiting · '
          '${d['confirmed_bookings'] ?? 0} real confirmed bookings',
          style: text,
        ),
        const SectionTitle('Annual registration (separate)'),
        Text(
          centers.isEmpty
              ? 'No center is authorized for annual registration, so this '
                    'switch opens none. Authorize a center on its own page: '
                    'Centers › the center › Annual registration.'
              : 'These centers were authorized separately and take '
                    'registrations while the switch is on: ${centers.join(', ')}. '
                    'Change that on each center\'s page.',
          style: text,
        ),
        const SectionTitle('History'),
        if (history.isEmpty)
          Text('Never changed here.', style: text)
        else
          for (final h in history)
            Text(
              '${'${h['at']}'.replaceFirst('T', ' ').split('.').first} · '
              '${h['enabled'] == true ? 'on' : 'off'} · '
              '${h['by'] ?? 'removed account'}: ${h['reason']}',
              style: context.appText.caption,
            ),
      ],
    );
  }

  Future<void> _switchOn(BuildContext context, WidgetRef ref) async {
    final values = await askForm(
      context,
      title: 'Switch real bookings on?',
      message:
          'Classes you have opened, and whose organizer takes requests, will '
          'accept real requests from students. Give a reason of at least 10 '
          'characters, then type $confirmationWords.',
      confirmLabel: 'Switch on',
      fields: const [
        FormFieldSpec('reason', 'Reason', lines: 2),
        FormFieldSpec('words', 'Type $confirmationWords'),
      ],
    );
    if (values == null || !context.mounted) return;
    await runAndSay(context, ref, 'admin_set_real_bookings', {
      'p_enabled': true,
      'p_reason': values['reason'],
      'p_confirmation': values['words'],
    }, 'Real bookings are switched on.');
  }

  Future<void> _switchOff(
    BuildContext context,
    WidgetRef ref,
    Map<String, Object?> d,
  ) => askAndRun(
    context,
    ref,
    title: 'Switch real bookings off?',
    message:
        'No new request and no confirmation of a waiting one. Waiting requests '
        'expire at their usual time unless you switch it on again. Confirmed '
        'bookings are kept. Give a reason of at least 10 characters.',
    confirmLabel: 'Switch off',
    minLength: 10,
    function: 'admin_set_real_bookings',
    params: (reason) => {'p_enabled': false, 'p_reason': reason},
    done: 'Real bookings are switched off.',
  );
}
