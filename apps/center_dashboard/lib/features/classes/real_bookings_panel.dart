import 'package:flutter/material.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_center_dashboard/data/center_management_repository.dart';

/// "Real bookings" (pre-launch refinement, Part 9): before an owner tries to
/// open bookings for a real class, it says what is still missing (center
/// verification, a written agreement in effect, Thanawia opening real
/// bookings). Demo centers see a short note instead: their bookings are a
/// labelled simulation.
class RealBookingsPanel extends StatelessWidget {
  const RealBookingsPanel({required this.eligibility, super.key});

  final BookingEligibility eligibility;

  @override
  Widget build(BuildContext context) {
    final e = eligibility;
    final colors = context.appColors;
    final secondary = context.appText.bodyMedium.copyWith(
      color: colors.textSecondary,
    );
    if (e.demo) {
      return Text(
        'Demo center: bookings here are a labelled simulation with fictional '
        'data. Nothing is real and nothing is charged.',
        style: secondary,
      );
    }
    final until = e.agreementUntil;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                e.eligible ? Icons.verified_outlined : Icons.lock_outline,
                color: e.eligible
                    ? colors.success
                    : Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.s8),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    e.eligible
                        ? 'Real bookings: your center is eligible. Thanawia opens each class.'
                        : 'Real bookings are not open for your center yet',
                    style: context.appText.titleMedium,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          if (e.eligible)
            Text(
              'Written agreement ${e.agreementReference ?? ''}'
              '${until == null ? '' : ', in effect until ${fmtDateYear(CalendarDate(until.year, until.month, until.day))}'}.',
              style: secondary,
            )
          else ...[
            Text(
              'You can prepare classes, times and periods now. Bookings open '
              'only when all of this is done:',
              style: secondary,
            ),
            const SizedBox(height: AppSpacing.s8),
            if (e.agreementReference != null && e.agreementStatus != 'active')
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                child: Text(switch (e.agreementStatus) {
                  'scheduled' =>
                    'Written agreement ${e.agreementReference} is recorded, '
                        'but it is not in effect yet'
                        '${e.agreementFrom == null ? '' : ': it starts on ${fmtDateYear(CalendarDate(e.agreementFrom!.year, e.agreementFrom!.month, e.agreementFrom!.day))}'}.',
                  'expired' =>
                    'Written agreement ${e.agreementReference} has ended.',
                  _ => 'Written agreement ${e.agreementReference} is recorded.',
                }, style: secondary),
              ),
            for (final r in e.reasons)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('•  '),
                    Expanded(
                      child: Text(
                        eligibilityReasonText(r),
                        style: context.appText.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
