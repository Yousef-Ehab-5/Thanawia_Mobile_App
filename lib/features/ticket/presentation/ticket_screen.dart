import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_page.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/ticket_display.dart';
import 'package:thanawia/features/ticket/presentation/ticket_notifier.dart';

/// My ticket: the QR code and the typed code of one lecture of a confirmed
/// booking, the lecture's attendance state and its cash balance. The code is
/// signed by the server and changes every few seconds; this screen only draws
/// what it is given.
class TicketScreen extends ConsumerWidget {
  const TicketScreen({required this.ticketKey, super.key});

  final TicketKey ticketKey;

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/schedule');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(ticketNotifierProvider(ticketKey));
    final notifier = ref.read(ticketNotifierProvider(ticketKey).notifier);
    return switch (state) {
      TicketLoading() => AppPage(
        title: 'My ticket',
        onBack: () => _back(context),
        children: const [
          AppLoadingRegion(
            semanticLabel: 'Loading ticket',
            child: SizedBox(height: 320),
          ),
        ],
      ),
      TicketUnavailable() => AppPage(
        title: 'My ticket',
        onBack: () => _back(context),
        children: [
          AppStateView(
            icon: Icons.confirmation_number_outlined,
            title: 'No ticket for this lecture',
            message:
                'Tickets exist only for lectures of a confirmed booking. '
                'Check your Schedule.',
            actionLabel: 'Back',
            actionStyle: AppStateActionStyle.primary,
            onAction: () => _back(context),
          ),
        ],
      ),
      TicketFailed(:final offline) => AppPage(
        title: 'My ticket',
        onBack: () => _back(context),
        children: [
          AppStateView(
            icon: offline ? Icons.wifi_off : Icons.error_outline,
            title: offline ? 'You are offline' : 'Something went wrong',
            message: offline
                ? 'Your ticket needs a connection, because the QR code is '
                      'renewed every few seconds.'
                : 'We couldn\'t load your ticket.',
            tone: offline ? AppStateTone.neutral : AppStateTone.error,
            actionLabel: 'Try again',
            actionStyle: AppStateActionStyle.primary,
            onAction: () => unawaited(notifier.retry()),
          ),
        ],
      ),
      TicketLoaded(:final display) => AppPage(
        title: 'My ticket',
        onBack: () => _back(context),
        onRefresh: notifier.retry,
        children: _loaded(context, display),
      ),
    };
  }

  List<Widget> _loaded(BuildContext context, TicketDisplay d) {
    final colors = context.appColors;
    return [
      if (d.isDemo) ...[
        const AppMessageBanner(
          message:
              'Demo ticket: this QR code is a placeholder. No center '
              'accepts it and nothing is recorded.',
          tone: AppBannerTone.warning,
        ),
        const SizedBox(height: AppSpacing.s12),
      ],
      AppHeading(d.title, subtitle: d.where),
      const SizedBox(height: AppSpacing.s4),
      Text(d.when, style: context.appText.bodyLarge),
      if (d.studentLine != null)
        Text(
          d.studentLine!,
          style: context.appText.bodyMedium.copyWith(
            color: colors.textSecondary,
          ),
        ),
      const SizedBox(height: AppSpacing.s12),
      Align(
        alignment: Alignment.centerLeft,
        child: AppStatusBadge(label: d.statusLabel, tone: _tone(d.tone)),
      ),
      const SizedBox(height: AppSpacing.s12),
      if (d.qrText != null)
        _QrCard(display: d)
      else
        AppMessageBanner(message: d.explanation, tone: _banner(d.tone)),
      if (d.qrText != null) ...[
        const SizedBox(height: AppSpacing.s12),
        Text(d.explanation, style: context.appText.bodyMedium),
      ],
      const SizedBox(height: AppSpacing.s16),
      Semantics(
        label: d.paymentSemantic,
        container: true,
        child: AppCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.payments_outlined, color: colors.textSecondary),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Text(d.paymentLine, style: context.appText.bodyMedium),
              ),
            ],
          ),
        ),
      ),
      if (d.address != null) ...[
        const SizedBox(height: AppSpacing.s8),
        AppCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.place_outlined, color: colors.textSecondary),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Text(d.address!, style: context.appText.bodyMedium),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: AppSpacing.s12),
      Text(
        'Payment is made in cash at the center and is separate from '
        'attendance. Thanawia does not take payments in the app.',
        style: context.appText.caption.copyWith(color: colors.textSecondary),
      ),
    ];
  }
}

AppBadgeTone _tone(TicketTone t) => switch (t) {
  TicketTone.neutral => AppBadgeTone.neutral,
  TicketTone.info => AppBadgeTone.info,
  TicketTone.success => AppBadgeTone.success,
  TicketTone.warning => AppBadgeTone.warning,
  TicketTone.error => AppBadgeTone.error,
};

AppBannerTone _banner(TicketTone t) => switch (t) {
  TicketTone.success => AppBannerTone.success,
  TicketTone.warning => AppBannerTone.warning,
  TicketTone.error => AppBannerTone.error,
  _ => AppBannerTone.info,
};

/// The QR code on a white card (scanners need dark modules on a light
/// background in every theme) with the typed code under it.
class _QrCard extends StatelessWidget {
  const _QrCard({required this.display});

  final TicketDisplay display;

  @override
  Widget build(BuildContext context) {
    final code = display.code;
    return Semantics(
      label:
          'QR code ticket for ${display.title}. '
          'Backup code ${code ?? ''}.',
      container: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.appColors.border),
        ),
        child: Column(
          children: [
            ExcludeSemantics(
              child: QrImageView(
                data: display.qrText!,
                size: 240,
                backgroundColor: Colors.white,
                errorCorrectionLevel: QrErrorCorrectLevel.M,
                eyeStyle: const QrEyeStyle(
                  eyeShape: QrEyeShape.square,
                  color: Colors.black,
                ),
                dataModuleStyle: const QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: Colors.black,
                ),
              ),
            ),
            if (code != null) ...[
              const SizedBox(height: AppSpacing.s12),
              Text(
                'Backup code',
                style: context.appText.caption.copyWith(
                  color: const Color(0xFF475569),
                ),
              ),
              Text(
                code,
                key: const Key('ticket-code'),
                style: context.appText.titleLarge.copyWith(
                  color: Colors.black,
                  letterSpacing: 3,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
