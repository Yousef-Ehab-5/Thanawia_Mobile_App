@Tags(['supabase'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../data/auth/auth_repository_contract.dart';
import 'supabase_test_config.dart';

// The AuthRepository contract against a REAL Supabase server (the local test
// stack), the same checks the Demo implementation passes in
// test/data/auth/demo_auth_contract_test.dart. Skipped, with the reason shown,
// when no local stack is configured. Not run in this repository's checks yet:
// Docker is not installed on the development machine (checklist L1 to L3).
//
// Run with the stack started with Confirm email OFF (the default config.toml):
//   flutter test test/supabase_integration --tags supabase

void main() {
  authRepositoryContract(
    name: 'Supabase (local stack, Confirm email off)',
    create: () async => newTestPhone(),
    unique: uniqueTag,
    skipWhen: () =>
        SupabaseTestConfig.unavailable || SupabaseTestConfig.confirmEmail,
    skipReason:
        SupabaseTestConfig.problem ??
        'The stack runs with Confirm email on; this suite needs it off.',
  );
}
