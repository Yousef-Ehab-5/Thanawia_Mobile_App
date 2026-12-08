import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_admin_dashboard/ui/server_actions.dart';
import 'package:thanawia_dashboard_kit/independence_words.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';

/// Whether a real center takes annual registrations. It is separate from class
/// booking: opening a class never opens this. Changed by a platform owner.
class CenterRegistrationSection extends ConsumerWidget {
  const CenterRegistrationSection({required this.centerId, super.key});

  final String centerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOwner = ref.watch(identityProvider).isOwner;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Annual registration'),
        ServerPanel(
          query: ServerQuery('admin_center_registration', {
            'p_center_id': centerId,
          }),
          message: independenceMessage,
          builder: (context, data) {
            final authorized = data['authorized'] == true;
            final reasons = [
              for (final r
                  in data['block_reasons'] as List<Object?>? ?? const [])
                bookingBlockLabel(r! as String),
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data['open'] == true
                      ? 'Open to students.'
                      : authorized
                      ? 'Authorized, but still blocked.'
                      : 'Closed. It is not opened by class booking.',
                  style: context.appText.bodyMedium,
                ),
                if (data['open'] != true && reasons.isNotEmpty)
                  Text(
                    '${reasons.join('; ')}.',
                    style: context.appText.caption,
                  ),
                if (isOwner)
                  OutlinedButton(
                    onPressed: () => unawaited(
                      askAndRun(
                        context,
                        ref,
                        title: authorized
                            ? 'Close annual registration?'
                            : 'Open annual registration?',
                        message: authorized
                            ? 'No new registrations are accepted. Existing '
                                  'ones stay.'
                            : 'Students will be able to send their details to '
                                  'this center.',
                        confirmLabel: authorized ? 'Close' : 'Open',
                        minLength: 10,
                        function: 'admin_set_center_registration',
                        params: (reason) => {
                          'p_center_id': centerId,
                          'p_open': !authorized,
                          'p_reason': reason,
                        },
                        done: authorized
                            ? 'Registration closed.'
                            : 'Registration opened.',
                      ),
                    ),
                    child: Text(
                      authorized ? 'Close registration' : 'Open registration',
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
