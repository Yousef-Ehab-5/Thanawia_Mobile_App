import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/auth/auth_repository.dart';

/// The delete-account screen's state.
final class DeleteAccountState {
  const DeleteAccountState({this.submitting = false, this.message});

  final bool submitting;

  /// What went wrong, shown above the button.
  final String? message;
}

final deleteAccountProvider =
    NotifierProvider.autoDispose<DeleteAccountNotifier, DeleteAccountState>(
      DeleteAccountNotifier.new,
    );

/// Deletes the signed-in student's account after asking for the password again.
/// Success signs the student out (the router then shows Sign in); the screen
/// does not navigate by itself.
class DeleteAccountNotifier extends Notifier<DeleteAccountState> {
  @override
  DeleteAccountState build() => const DeleteAccountState();

  Future<void> delete(String password) async {
    if (state.submitting) return;
    if (password.isEmpty) {
      state = const DeleteAccountState(
        message: 'Enter your password to confirm.',
      );
      return;
    }
    state = const DeleteAccountState(submitting: true);
    final result = await ref
        .read(authRepositoryProvider)
        .deleteAccount(password: password);
    if (!ref.mounted) return;
    state = switch (result) {
      Err(:final failure) => DeleteAccountState(
        message: failure is OfflineFailure
            ? 'You\'re offline. Check your connection and try again.'
            : 'We couldn\'t delete the account. Please try again.',
      ),
      Ok(value: AuthRefusal.invalidCredentials) => const DeleteAccountState(
        message: 'That password is not right.',
      ),
      Ok(value: AuthRefusal.tooManyAttempts) => const DeleteAccountState(
        message: 'Too many attempts. Please wait a minute and try again.',
      ),
      Ok(value: final AuthRefusal _) => const DeleteAccountState(
        message: 'We couldn\'t delete the account. Please try again.',
      ),
      // Deleted: the student is signed out and the router leads to Sign in.
      Ok() => const DeleteAccountState(),
    };
  }
}
