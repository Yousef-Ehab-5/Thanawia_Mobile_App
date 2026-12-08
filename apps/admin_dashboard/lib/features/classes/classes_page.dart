import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';

import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/features/classes/class_booking_panels.dart';
import 'package:thanawia_admin_dashboard/features/classes/classification_dialog.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_format.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// Every class (group) with the seats of its periods that have not ended,
/// counted by the server. Classes are managed by their centers.
class ClassesPage extends ConsumerWidget {
  const ClassesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(classesProvider);
    return PageBody(
      children: [
        const ClassReviewsPanel(),
        const ListToolbar(
          list: AdminList.classes,
          searchHint: 'Subject, teacher, group or center',
          filters: [
            ('all', 'All'),
            ('published', 'Listed'),
            ('draft', 'Draft'),
            ('unlisted', 'Archived'),
            ('unclassified', 'Needs classification'),
          ],
        ),
        ...inlineAsync(
          value: page,
          what: 'the classes',
          builder: (p) => [
            if (p.rows.isEmpty)
              const EmptyNote(
                icon: Icons.groups_outlined,
                title: 'No class matches',
              ),
            for (final c in p.rows) _ClassTile(c),
            Pager(list: AdminList.classes, total: p.total),
          ],
        ),
      ],
    );
  }
}

String _periodLine(PeriodSeats s) =>
    '${s.label} (${dateRange(s.startsOn, s.endsOn)}): ${s.confirmed} confirmed'
    '${s.held > 0 ? ', ${s.held} waiting' : ''} of ${s.quota}'
    '${s.seatsLeft == null ? '' : ' · ${s.seatsLeft} left'}';

class _ClassTile extends StatelessWidget {
  const _ClassTile(this.c);

  final ClassRow c;

  @override
  Widget build(BuildContext context) {
    final place = [?c.centerName, ?c.branch].join(' · ');
    return ListRow(
      title: c.title,
      pills: [
        StatusPill(listingLabel(c.status), tone: listingTone(c.status)),
        StatusPill(
          c.bookingsEnabled
              ? 'Organizer: requests on'
              : 'Organizer: requests off',
          tone: c.bookingsEnabled ? PillTone.info : PillTone.neutral,
        ),
        if (c.isDemo) const StatusPill('Demo'),
        if (!c.classified)
          const StatusPill('Needs classification', tone: PillTone.warn),
      ],
      onTap: () => unawaited(showClassificationDialog(context, c)),
      subtitle: [
        if (place.isEmpty) 'Independent class' else place,
        c.classificationText ?? 'Not classified yet',
        if (c.periods.isEmpty) 'No current period',
        for (final s in c.periods) _periodLine(s),
      ].join('\n'),
      trailing: SizedBox(
        width: 160,
        child: Column(
          children: [
            TextButton.icon(
              icon: const Icon(Icons.event_available_outlined),
              label: const Text('Booking'),
              onPressed: () => unawaited(
                showClassBookingDialog(
                  context,
                  offeringId: c.id,
                  title: c.title,
                ),
              ),
            ),
            for (final s in c.periods)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                child: ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${s.confirmed}'
                        '${s.held > 0 ? ' + ${s.held}' : ''} / ${s.quota}',
                        style: context.appText.caption,
                      ),
                      const SizedBox(height: 2),
                      FillBar(
                        quota: s.quota,
                        confirmed: s.confirmed,
                        held: s.held,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
