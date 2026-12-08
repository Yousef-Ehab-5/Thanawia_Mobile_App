import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/auth/account_rules.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_bar_symbol.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_choice_sheet.dart';
import 'package:thanawia/design_system/widgets/app_location_picker.dart';
import 'package:thanawia/design_system/widgets/app_page.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';
import 'package:thanawia/design_system/widgets/app_sheet.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_text_field.dart';
import 'package:thanawia/display/location_choices.dart';
import 'package:thanawia/display/proto_format.dart';
import 'package:thanawia/features/auth/presentation/auth_notifiers.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// Create an account: the student's names, date of birth, email, password, and
/// study details (area, education system, grade and branch). The branch is asked
/// only when the system and grade have branches, with the choices of that system
/// and grade. The account and the student's profile are created together.
///
/// With [completeProfile] it is "Complete your student profile": the same
/// student details without email and password, for an account that signed in
/// without a student profile (for example a center owner who is also a
/// student). Leaving it signs that account out again.
class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({this.completeProfile = false, super.key});

  final bool completeProfile;

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  final _last = TextEditingController();
  final _whatsapp = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    _last.dispose();
    _whatsapp.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _typed() {
    ref
        .read(signUpProvider.notifier)
        .setText(
          firstName: _first.text,
          secondName: _second.text,
          lastName: _last.text,
          whatsappNumber: _whatsapp.text,
          email: _email.text,
          password: _password.text,
        );
  }

  void _back() {
    if (widget.completeProfile) {
      unawaited(_leave());
      return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RoutePaths.signInPath);
    }
  }

  Future<void> _leave() async {
    await ref.read(signUpProvider.notifier).leave();
    if (mounted) context.go(RoutePaths.signInPath);
  }

  Future<void> _pickDate() async {
    final today = ref.read(clockProvider).today();
    final first = DateTime(today.year - maxStudentAge, today.month, today.day);
    final last = DateTime(today.year - minStudentAge, today.month, today.day);
    final current = ref.read(signUpProvider).dateOfBirth;
    final initial = current != null
        ? DateTime(current.year, current.month, current.day)
        : DateTime(today.year - 16, today.month, today.day);
    // As for the sheets: do not hand the keyboard back to a text field on close.
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: 'Date of birth',
    );
    if (picked == null || !mounted) return;
    ref
        .read(signUpProvider.notifier)
        .setDateOfBirth(CalendarDate(picked.year, picked.month, picked.day));
  }

  /// The same two-level location picker as the rest of the app.
  Future<void> _chooseArea(AreaId? current) async {
    final l10n = AppLocalizations.of(context);
    ref.read(refreshPlacesProvider)();
    final chosen = await showAppModalSheet<String>(
      context: context,
      title: 'Where do you live?',
      closeLabel: l10n.closeAreaOptions,
      fillHeight: true,
      bodyBuilder: (_) => Consumer(
        builder: (context, ref, _) => AppLocationPicker(
          view: ref.watch(locationViewProvider(current)),
          labels: locationPickerLabels(l10n),
          selectedKey: current?.value,
          onSelected: (key) => Navigator.of(context).pop(key),
          onRetry: ref.read(refreshPlacesProvider),
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    ref.read(signUpProvider.notifier).setArea(AreaId(chosen));
  }

  Future<T?> _choose<T>(
    String title,
    List<AppChoiceOption<T>> options,
    T? selected,
  ) {
    return showAppChoiceSheet<T>(
      context: context,
      title: title,
      closeLabel: 'Close',
      fillHeightAtLargeText: true,
      options: options,
      selected: selected,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(signUpProvider);
    final notifier = ref.read(signUpProvider.notifier);
    final catalog = ref.watch(studyCatalogProvider);
    final issues = state.issues;
    final colors = context.appColors;

    if (state.confirmEmail != null) {
      return AppPage(
        trailing: const AppBarSymbol(),
        title: 'Check your email',
        onBack: () => context.go(RoutePaths.signInPath),
        children: [
          const SizedBox(height: AppSpacing.s24),
          Icon(
            Icons.mark_email_read_outlined,
            size: 56,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: AppSpacing.s16),
          Text(
            'Check your email',
            style: context.appText.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.s8),
          // The same words for a new and for an existing address, so nobody can
          // learn from this screen whether an account exists.
          Text(
            'If ${state.confirmEmail} can be used for a new account, we have '
            'sent it a message. Open the link in it to finish. Nothing '
            'arrived? Check your spam folder, or send it again below.',
            style: context.appText.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          if (state.resendMessage != null) ...[
            const SizedBox(height: AppSpacing.s16),
            AppMessageBanner(
              message: state.resendMessage!,
              tone: AppBannerTone.info,
            ),
          ],
          const SizedBox(height: AppSpacing.s24),
          AppSecondaryButton(
            label: state.canResend
                ? 'Send it again'
                : 'Sent. Try again in a minute',
            expand: true,
            onPressed: state.canResend && !state.resending
                ? () => unawaited(notifier.resend())
                : null,
          ),
          const SizedBox(height: AppSpacing.s12),
          AppPrimaryButton(
            label: 'Go to sign in',
            expand: true,
            onPressed: () => context.go(RoutePaths.signInPath),
          ),
        ],
      );
    }

    final study = state.study;
    final area = study.areaId == null ? null : catalog.area(study.areaId!);
    final choice = study.systemChoice;
    final system = choice is DecidedSystem ? catalog.system(choice.id) : null;
    final grade = study.gradeId == null ? null : catalog.grade(study.gradeId!);
    final tracks = state.tracks(catalog);
    final track = study.trackId == null ? null : catalog.track(study.trackId!);

    Widget selector({
      required String label,
      required String? value,
      required String placeholder,
      required VoidCallback onTap,
      String? error,
    }) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSelectorField(
            label: label,
            value: value ?? placeholder,
            isPlaceholder: value == null,
            semanticLabel:
                '$label: ${value ?? "not chosen"}. Double-tap to '
                'change.',
            onTap: onTap,
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 4),
              child: Text(
                error,
                style: context.appText.caption.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
        ],
      );
    }

    final completing = widget.completeProfile;
    return AppPage(
      trailing: const AppBarSymbol(),
      title: completing ? 'Student profile' : 'Create account',
      onBack: _back,
      children: [
        if (completing)
          const AppHeading(
            'Complete your student profile',
            subtitle:
                'Your account has no student profile yet (for example, it '
                'was made for a dashboard). Add your student details to use '
                'Thanawia as a student. Your other roles do not change.',
          )
        else
          const AppHeading(
            'Create your account',
            subtitle:
                'It takes a minute. You can change your study details '
                'later in Profile.',
          ),
        const SizedBox(height: AppSpacing.s16),
        _section(context, 'About you'),
        AppTextField(
          label: 'First name',
          controller: _first,
          icon: Icons.person_outline,
          errorText: issues[SignUpField.firstName],
          autofillHints: const [AutofillHints.givenName],
          textInputAction: TextInputAction.next,
          onChanged: (_) => _typed(),
        ),
        const SizedBox(height: AppSpacing.s12),
        AppTextField(
          label: 'Second name',
          controller: _second,
          icon: Icons.person_outline,
          errorText: issues[SignUpField.secondName],
          textInputAction: TextInputAction.next,
          onChanged: (_) => _typed(),
        ),
        const SizedBox(height: AppSpacing.s12),
        AppTextField(
          label: 'Last name',
          controller: _last,
          icon: Icons.person_outline,
          errorText: issues[SignUpField.lastName],
          autofillHints: const [AutofillHints.familyName],
          textInputAction: TextInputAction.next,
          onChanged: (_) => _typed(),
        ),
        const SizedBox(height: AppSpacing.s12),
        selector(
          label: 'Date of birth',
          value: state.dateOfBirth == null
              ? null
              : fmtDateYear(state.dateOfBirth!),
          placeholder: 'Choose a date',
          error: issues[SignUpField.dateOfBirth],
          onTap: () => unawaited(_pickDate()),
        ),
        const SizedBox(height: AppSpacing.s12),
        AppTextField(
          label: 'WhatsApp number',
          controller: _whatsapp,
          icon: Icons.phone_outlined,
          keyboardType: TextInputType.phone,
          errorText: issues[SignUpField.whatsapp],
          autofillHints: const [AutofillHints.telephoneNumber],
          textInputAction: TextInputAction.next,
          onChanged: (_) => _typed(),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4, left: 4),
          child: Text(
            'A mobile number with WhatsApp, for example 010 1234 5678.',
            style: context.appText.caption.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        if (!completing) ...[
          _section(context, 'Your account'),
          AppTextField(
            label: 'Email',
            controller: _email,
            icon: Icons.mail_outline,
            keyboardType: TextInputType.emailAddress,
            errorText: issues[SignUpField.email],
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
            onChanged: (_) => _typed(),
          ),
          const SizedBox(height: AppSpacing.s12),
          AppTextField(
            label: 'Password',
            controller: _password,
            icon: Icons.lock_outline,
            obscurable: true,
            showPasswordLabel: 'Show password',
            hidePasswordLabel: 'Hide password',
            errorText: issues[SignUpField.password],
            autofillHints: const [AutofillHints.newPassword],
            textInputAction: TextInputAction.done,
            onChanged: (_) => _typed(),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4),
            child: Text(
              'At least 8 characters, with a letter and a number.',
              style: context.appText.caption.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ),
        ],
        _section(context, 'Your studies'),
        selector(
          label: 'Area',
          value: area == null ? null : '${area.name}, ${area.governorate}',
          placeholder: 'Where you live',
          error: issues[SignUpField.area],
          onTap: () => unawaited(_chooseArea(study.areaId)),
        ),
        const SizedBox(height: AppSpacing.s12),
        selector(
          label: 'Education system',
          value: system?.name,
          placeholder: 'Choose one',
          error: issues[SignUpField.system],
          onTap: () => unawaited(() async {
            final id = await _choose<EducationSystemId>('Education system', [
              for (final s in catalog.selectableSystems())
                AppChoiceOption(
                  value: s.id,
                  label: s.name,
                  icon: Icons.account_balance_outlined,
                ),
            ], choice is DecidedSystem ? choice.id : null);
            if (id != null) notifier.setSystem(id);
          }()),
        ),
        const SizedBox(height: AppSpacing.s12),
        selector(
          label: 'Grade',
          value: grade?.name,
          placeholder: 'Choose one',
          error: issues[SignUpField.grade],
          onTap: () => unawaited(() async {
            final id = await _choose<GradeId>('Grade', [
              for (final g in catalog.selectableGrades())
                AppChoiceOption(
                  value: g.id,
                  label: g.name,
                  icon: Icons.school_outlined,
                ),
            ], study.gradeId);
            if (id != null) notifier.setGrade(id);
          }()),
        ),
        const SizedBox(height: AppSpacing.s12),
        if (system != null && grade != null && tracks.isEmpty)
          Text(
            '${grade.name} has no branch yet. You choose one in Secondary 2.',
            style: context.appText.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          )
        else if (tracks.isNotEmpty)
          selector(
            label: 'Branch',
            value: track?.name,
            placeholder: 'Choose your branch',
            error: issues[SignUpField.track],
            onTap: () => unawaited(() async {
              final id = await _choose<AcademicTrackId>('Your branch', [
                for (final t in tracks)
                  AppChoiceOption(
                    value: t.id,
                    label: t.name,
                    icon: Icons.alt_route_outlined,
                  ),
              ], study.trackId);
              if (id != null) notifier.setTrack(id);
            }()),
          ),
        if (state.message != null) ...[
          const SizedBox(height: AppSpacing.s16),
          AppMessageBanner(message: state.message!, tone: AppBannerTone.error),
        ],
        const SizedBox(height: AppSpacing.s16),
        AppPrimaryButton(
          label: completing ? 'Save student profile' : 'Create account',
          expand: true,
          loading: state.submitting,
          onPressed: () =>
              unawaited(notifier.submit(completeProfile: completing)),
        ),
        const SizedBox(height: AppSpacing.s8),
        Align(
          child: AppTextLink(
            label: completing
                ? 'Not a student? Sign out'
                : 'I already have an account',
            onPressed: _back,
          ),
        ),
      ],
    );
  }

  Widget _section(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.s24, bottom: AppSpacing.s12),
    child: Semantics(
      header: true,
      child: Text(title, style: context.appText.titleLarge),
    ),
  );
}
