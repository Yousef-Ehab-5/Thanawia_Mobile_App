import 'dart:async';

import 'package:flutter/material.dart' hide FormField;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_rules.dart'
    show FormField;
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_page.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/design_system/widgets/app_text_field.dart';
import 'package:thanawia/display/booking_notices.dart';
import 'package:thanawia/features/registration/presentation/registration_notifier.dart';

/// Annual registration at a center (R3, prototype): what registration is, the
/// student's study details, the guardian's contact, consent, and the result.
/// A labelled demo simulation: nothing is sent anywhere.
class RegistrationScreen extends ConsumerStatefulWidget {
  const RegistrationScreen({
    required this.centerId,
    this.registrationId,
    super.key,
  });

  final CenterId centerId;
  final RegistrationId? registrationId;

  @override
  ConsumerState<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends ConsumerState<RegistrationScreen> {
  final _student = TextEditingController();
  final _guardian = TextEditingController();
  final _guardianPhone = TextEditingController();
  final _studentPhone = TextEditingController();
  final _school = TextEditingController();
  final _note = TextEditingController();
  bool _filled = false;

  RegistrationRequest get _request =>
      RegistrationRequest(widget.centerId, widget.registrationId);

  @override
  void dispose() {
    _student.dispose();
    _guardian.dispose();
    _guardianPhone.dispose();
    _studentPhone.dispose();
    _school.dispose();
    _note.dispose();
    super.dispose();
  }

  void _fill(RegistrationValues v) {
    if (_filled) return;
    _filled = true;
    _student.text = v.studentName;
    _guardian.text = v.guardianName;
    _guardianPhone.text = v.guardianPhone;
    _studentPhone.text = v.studentPhone;
    _school.text = v.school;
    _note.text = v.note;
  }

  void _changed(RegistrationValues current, {bool? consent}) {
    ref
        .read(registrationFlowProvider(_request).notifier)
        .setValues(
          current.copyWith(
            studentName: _student.text,
            guardianName: _guardian.text,
            guardianPhone: _guardianPhone.text,
            studentPhone: _studentPhone.text,
            school: _school.text,
            note: _note.text,
            consent: consent,
          ),
        );
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RoutePaths.center(widget.centerId.value));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(registrationFlowProvider(_request));
    final notifier = ref.read(registrationFlowProvider(_request).notifier);
    final editing = widget.registrationId != null;
    final title = editing ? 'Edit registration' : 'Register at this center';
    return switch (state) {
      RegistrationFlowLoading() => AppPage(
        title: title,
        onBack: _back,
        children: const [
          AppLoadingRegion(
            semanticLabel: 'Loading registration',
            child: SizedBox(height: 240),
          ),
        ],
      ),
      RegistrationFlowFailed(:final offline) => AppPage(
        title: title,
        onBack: _back,
        children: [
          AppStateView(
            icon: offline ? Icons.wifi_off_outlined : Icons.error_outline,
            title: offline ? 'You\'re offline' : 'Something went wrong',
            message: 'We couldn\'t load the registration form.',
            actionLabel: 'Try again',
            actionStyle: AppStateActionStyle.primary,
            onAction: () => unawaited(notifier.retry()),
          ),
        ],
      ),
      RegistrationFlowReady(:final done?) => _success(context, state, done),
      RegistrationFlowReady() => _form(context, state, title, notifier),
    };
  }

  Widget _success(
    BuildContext context,
    RegistrationFlowReady state,
    Registration done,
  ) {
    final note = ref.watch(demoDataActiveProvider)
        ? '\n\n${ref.watch(bookingNoticesProvider).registrationSentNote}'
        : '';
    return AppPage(
      title: 'Registration sent',
      onBack: _back,
      children: [
        const SizedBox(height: AppSpacing.s24),
        Icon(
          Icons.mark_email_read_outlined,
          size: 56,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: AppSpacing.s16),
        Text(
          'Your registration is pending',
          style: context.appText.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          '${state.centerName} will review it. You can edit it until then, '
          'and book classes once it is confirmed.$note',
          style: context.appText.bodyMedium.copyWith(
            color: context.appColors.textSecondary,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.s24),
        AppPrimaryButton(
          label: 'View registration',
          expand: true,
          onPressed: () =>
              context.pushReplacement(RoutePaths.registration(done.id.value)),
        ),
        const SizedBox(height: AppSpacing.s12),
        AppSecondaryButton(
          label: 'Back to the center',
          expand: true,
          onPressed: _back,
        ),
      ],
    );
  }

  Widget _form(
    BuildContext context,
    RegistrationFlowReady state,
    String title,
    RegistrationNotifier notifier,
  ) {
    _fill(state.values);
    final policy = state.policy;
    final demo = ref.watch(demoDataActiveProvider);
    final notices = ref.watch(bookingNoticesProvider);
    final blocked = state.blockedReason;
    final issues = state.issues;
    final v = state.values;
    return AppPage(
      title: title,
      onBack: _back,
      children: [
        AppHeading(
          state.centerName,
          subtitle: 'Annual registration · ${policy.year.label}',
        ),
        const SizedBox(height: AppSpacing.s12),
        if (demo) AppMessageBanner(message: notices.registrationBanner),
        const SizedBox(height: AppSpacing.s12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Registration vs booking',
                style: context.appText.titleMedium,
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                'Registration creates your record at this center for the '
                'year. You do it once a year.\nBooking reserves a place in one '
                'class. You book each class separately.\nRegistration does '
                'not reserve a class seat.',
                style: context.appText.bodyMedium,
              ),
              if (policy.fee != null) ...[
                const SizedBox(height: AppSpacing.s8),
                AppStatusBadge(
                  label: 'Registration fee ${policy.fee} (paid at the center)',
                  tone: AppBadgeTone.info,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        if (blocked != null) ...[
          AppMessageBanner(message: blocked, tone: AppBannerTone.warning),
        ] else ...[
          _studyCard(context, state),
          const SizedBox(height: AppSpacing.s16),
          AppTextField(
            label: 'Student\'s full name',
            controller: _student,
            icon: Icons.person_outline,
            errorText: issues[FormField.studentName],
            textInputAction: TextInputAction.next,
            onChanged: (_) => _changed(v),
          ),
          const SizedBox(height: AppSpacing.s12),
          AppTextField(
            label: 'Guardian\'s name',
            controller: _guardian,
            icon: Icons.family_restroom_outlined,
            errorText: issues[FormField.guardianName],
            textInputAction: TextInputAction.next,
            onChanged: (_) => _changed(v),
          ),
          const SizedBox(height: AppSpacing.s12),
          AppTextField(
            label: 'Guardian\'s mobile',
            controller: _guardianPhone,
            hintText: '01012345678',
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            errorText: issues[FormField.guardianPhone],
            textInputAction: TextInputAction.next,
            onChanged: (_) => _changed(v),
          ),
          const SizedBox(height: AppSpacing.s12),
          AppTextField(
            label: 'Student\'s mobile (optional)',
            controller: _studentPhone,
            icon: Icons.smartphone_outlined,
            keyboardType: TextInputType.phone,
            errorText: issues[FormField.studentPhone],
            textInputAction: TextInputAction.next,
            onChanged: (_) => _changed(v),
          ),
          const SizedBox(height: AppSpacing.s12),
          AppTextField(
            label: 'School (optional)',
            controller: _school,
            icon: Icons.school_outlined,
            errorText: issues[FormField.school],
            textInputAction: TextInputAction.next,
            onChanged: (_) => _changed(v),
          ),
          const SizedBox(height: AppSpacing.s12),
          AppTextField(
            label: 'Note for the center (optional)',
            controller: _note,
            icon: Icons.notes_outlined,
            errorText: issues[FormField.note],
            onChanged: (_) => _changed(v),
          ),
          const SizedBox(height: AppSpacing.s12),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: v.consent,
            onChanged: state.submitting
                ? null
                : (value) => _changed(v, consent: value ?? false),
            title: Text(
              'I agree to share this form with ${state.centerName}.',
              style: context.appText.bodyMedium,
            ),
          ),
          if (state.message != null) ...[
            const SizedBox(height: AppSpacing.s8),
            AppMessageBanner(
              message: state.message!,
              tone: AppBannerTone.error,
            ),
          ],
          const SizedBox(height: AppSpacing.s16),
          AppPrimaryButton(
            label: widget.registrationId != null
                ? 'Save changes'
                : 'Send registration',
            expand: true,
            loading: state.submitting,
            onPressed: () => unawaited(notifier.submit()),
          ),
        ],
      ],
    );
  }

  Widget _studyCard(BuildContext context, RegistrationFlowReady state) {
    return AppCard(
      onTap: () => unawaited(context.push(RoutePaths.studyPreferencesPath)),
      semanticLabel:
          'Study details: ${state.studySummary ?? "not set"}. Double-tap to change.',
      child: Row(
        children: [
          const Icon(Icons.menu_book_outlined),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Study details', style: context.appText.labelLarge),
                Text(
                  state.studySummary ?? 'Not set yet',
                  style: context.appText.bodyMedium.copyWith(
                    color: context.appColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}
