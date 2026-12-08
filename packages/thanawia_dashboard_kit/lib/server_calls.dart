import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// One server function call. The network boundary of the teacher independence
/// features (migrations 44 to 47): each app supplies Supabase, tests a fake.
typedef ServerCall =
    Future<Object?> Function(String function, Map<String, Object?> params);

ServerCall supabaseServerCall(SupabaseClient client) =>
    (function, params) => client
        .rpc<Object?>(function, params: params)
        .timeout(const Duration(seconds: 20));

/// Overridden by each app's composition root. Left alone, every call reports
/// that the feature is not available.
final serverCallProvider = Provider<ServerCall>(
  (ref) =>
      (_, _) async => throw const ServerRefusal('update_needed'),
);

/// Why a call did not do what was asked: a reason code of the server, or
/// `offline`, `update_needed` (the database lacks the function) or `failed`.
final class ServerRefusal implements Exception {
  const ServerRefusal(this.reason, [this.data = const {}]);

  final String reason;
  final Map<String, Object?> data;

  @override
  String toString() => 'ServerRefusal($reason)';
}

/// The answer as a map; throws [ServerRefusal] for anything else.
Future<Map<String, Object?>> serverAnswer(
  ServerCall call,
  String function,
  Map<String, Object?> params,
) async {
  final Object? raw;
  try {
    raw = await call(function, params);
  } on ServerRefusal {
    rethrow;
  } on PostgrestException catch (e) {
    // Function or table not in the database yet.
    throw ServerRefusal(
      const {'PGRST202', 'PGRST205', '42883', '42P01'}.contains(e.code)
          ? 'update_needed'
          : 'failed',
    );
  } on TimeoutException {
    throw const ServerRefusal('offline');
  } on Object {
    throw const ServerRefusal('offline');
  }
  if (raw is! Map) throw const ServerRefusal('failed');
  final answer = raw.cast<String, Object?>();
  final reason = answer['reason'];
  if (reason is String && answer['outcome'] != 'decided') {
    throw ServerRefusal(reason, answer);
  }
  return answer;
}

/// A read, compared by value so a rebuild does not load it again.
@immutable
final class ServerQuery {
  const ServerQuery(this.function, [this.params = const {}]);

  final String function;
  final Map<String, Object?> params;

  String get _key => '$function ${jsonEncode(params)}';

  @override
  bool operator ==(Object other) => other is ServerQuery && other._key == _key;

  @override
  int get hashCode => _key.hashCode;
}

final serverDataProvider = FutureProvider.autoDispose
    .family<Map<String, Object?>, ServerQuery>(
      (ref, query) => serverAnswer(
        ref.watch(serverCallProvider),
        query.function,
        query.params,
      ),
      retry: (_, _) => null,
    );

/// A change. On success every read of this kind is loaded again; the result is
/// the refusal, or null.
Future<ServerRefusal?> runServer(
  WidgetRef ref,
  String function,
  Map<String, Object?> params,
) async {
  final container = ProviderScope.containerOf(ref.context, listen: false);
  try {
    await serverAnswer(container.read(serverCallProvider), function, params);
    container.invalidate(serverDataProvider);
    return null;
  } on ServerRefusal catch (refusal) {
    return refusal;
  }
}

/// Loading, failure with Retry, or the loaded data.
class ServerPanel extends ConsumerWidget {
  const ServerPanel({
    required this.query,
    required this.message,
    required this.builder,
    super.key,
  });

  final ServerQuery query;

  /// The English sentence for a reason code.
  final String Function(String reason) message;

  final Widget Function(BuildContext context, Map<String, Object?> data)
  builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(serverDataProvider(query));
    final data = value.value;
    // A failed reload keeps what is on screen.
    if (data != null) return builder(context, data);
    if (!value.hasError) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final error = value.error;
    final reason = error is ServerRefusal ? error.reason : 'failed';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(message(reason)),
          if (reason != 'update_needed')
            TextButton(
              onPressed: () => ref.invalidate(serverDataProvider(query)),
              child: const Text('Retry'),
            ),
        ],
      ),
    );
  }
}

/// The rows of a list in a server answer.
List<Map<String, Object?>> rowsOf(Object? value) => [
  for (final row in value as List<Object?>? ?? const [])
    (row! as Map).cast<String, Object?>(),
];

String? textOf(Object? value) =>
    value is String && value.isNotEmpty ? value : null;
