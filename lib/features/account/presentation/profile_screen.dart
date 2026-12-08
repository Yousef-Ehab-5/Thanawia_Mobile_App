import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:thanawia/core/app_environment.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/auth/auth_repository.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/booking_notices.dart';
import 'package:thanawia/display/display_providers.dart';
import 'package:thanawia/display/notification_feed.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// Profile tab (feature `account`): who the student is, their study details,
/// registrations, notifications, books, and (in the demo) the center-staff
/// console and what this prototype is. The account screens (sign in, sign up)
/// arrive with the backend; the prototype shows one simulated student.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final text = context.appText;
    final summary = ref.watch(studySummaryProvider);
    final demo =
        prototypeFeaturesCompiledIn && ref.watch(demoDataActiveProvider);
    final notices = ref.watch(bookingNoticesProvider);
    final unread = ref.watch(unreadNotificationsProvider);
    final account = ref.watch(signedInAccountProvider);

    Widget row({
      required IconData icon,
      required String title,
      String? subtitle,
      required String path,
      Widget? trailing,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.s8),
        child: AppCard(
          onTap: () => unawaited(context.push(path)),
          semanticLabel: [title, ?subtitle].join('. '),
          child: Row(
            children: [
              ExcludeSemantics(child: Icon(icon, color: colors.textPrimary)),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleMedium),
                    if (subtitle != null) ...[
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        subtitle,
                        style: text.bodyMedium.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              ?trailing,
              ExcludeSemantics(
                child: Icon(Icons.chevron_right, color: colors.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.pageMargin,
            AppSpacing.pageMargin,
            AppSpacing.pageMargin,
            AppSpacing.pageMargin + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Semantics(
              header: true,
              child: Text(l10n.navProfile, style: text.display),
            ),
            const SizedBox(height: AppSpacing.s16),
            AppCard(
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: colors.primarySoft,
                    child: Icon(
                      Icons.person_outline,
                      color: Theme.of(context).colorScheme.primary,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account?.fullName ??
                              (demo ? 'Demo Student' : 'Student'),
                          style: text.titleMedium,
                        ),
                        Text(
                          account?.email ?? 'Student account',
                          style: text.bodyMedium.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                        if (demo && account == null) ...[
                          const SizedBox(height: AppSpacing.s8),
                          const AppStatusBadge(
                            label: 'Demo account',
                            tone: AppBadgeTone.info,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            if (account == null)
              row(
                icon: Icons.login_outlined,
                title: 'Sign in or create account',
                subtitle: 'Your account keeps your details on every device',
                path: RoutePaths.signInPath,
              ),
            row(
              icon: Icons.school_outlined,
              title: l10n.studyPreferencesTitle,
              subtitle: summary,
              path: RoutePaths.studyPreferencesPath,
            ),
            row(
              icon: Icons.assignment_outlined,
              title: 'My registrations',
              subtitle: 'Your annual registrations at centers',
              path: RoutePaths.registrationsPath,
            ),
            row(
              icon: Icons.notifications_none,
              title: 'Notifications',
              subtitle: unread == 0 ? 'Nothing new' : '$unread new',
              path: RoutePaths.notificationsPath,
            ),
            if (prototypeFeaturesCompiledIn && ref.watch(booksEnabledProvider))
              row(
                icon: Icons.menu_book_outlined,
                title: 'Study books',
                subtitle: 'Browse study books by subject',
                path: RoutePaths.booksPath,
              ),
            if (demo) ...[
              const SizedBox(height: AppSpacing.s16),
              Semantics(
                header: true,
                child: Text('Prototype tools', style: text.titleLarge),
              ),
              const SizedBox(height: AppSpacing.s8),
              row(
                icon: Icons.admin_panel_settings_outlined,
                title: 'Center staff console',
                subtitle: notices.staffEntrySubtitle,
                path: RoutePaths.staffPath,
              ),
              AppCard(
                child: Text(
                  notices.profileNote,
                  style: text.bodyMedium.copyWith(color: colors.textSecondary),
                ),
              ),
            ],
            if (account != null) ...[
              const SizedBox(height: AppSpacing.s8),
              AppCard(
                onTap: () => unawaited(() async {
                  final messenger = ScaffoldMessenger.of(context);
                  final result = await ref
                      .read(authRepositoryProvider)
                      .signOut();
                  if (result is Err<bool>) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text(
                          'We couldn\'t sign you out. Check your connection '
                          'and try again.',
                        ),
                      ),
                    );
                  }
                }()),
                semanticLabel: 'Sign out of ${account.email}',
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(Icons.logout, color: colors.textPrimary),
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(child: Text('Sign out', style: text.titleMedium)),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              AppCard(
                onTap: () =>
                    unawaited(context.push(RoutePaths.deleteAccountPath)),
                semanticLabel: 'Delete account',
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        Icons.delete_outline,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: Text(
                        'Delete account',
                        style: text.titleMedium.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.s8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: l10n.appTitle,
                ),
                child: Text(l10n.openSourceLicenses),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
