import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/live/live_sync.dart';
import 'package:thanawia/data/live/student_change_feed.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

// Phase 7D: the student's screens follow server signals; one subscription per
// signed-in student; polling while the connection is lost; nothing listened
// to in the background. Timers run on the test's fake clock (testWidgets).

// ignore_for_file: close_sinks (the test closes the container, not the feeds)

final class _Feed implements StudentChangeFeed {
  final controllers = <String, StreamController<LiveSignal>>{};
  final canceled = <String>[];

  @override
  Stream<LiveSignal> watch(String studentId) {
    final c = StreamController<LiveSignal>(
      onCancel: () => canceled.add(studentId),
    );
    controllers[studentId] = c;
    return c.stream;
  }

  void send(String student, LiveSignal s) => controllers[student]!.add(s);
}

final class _Account extends Notifier<String?> {
  @override
  String? build() => 'student-a';

  void set(String? id) => state = id;
}

final _account = NotifierProvider<_Account, String?>(_Account.new);

void main() {
  late _Feed feed;
  late ProviderContainer container;

  ProviderContainer start({bool withFeed = true}) {
    feed = _Feed();
    container = ProviderContainer(
      overrides: [
        accountScopeProvider.overrideWith((ref) => ref.watch(_account)),
        if (withFeed) studentChangeFeedProvider.overrideWithValue(feed),
      ],
    );
    container.listen(liveSyncProvider, (_, _) {});
    return container;
  }

  int revision() => container.read(dataRevisionProvider);

  testWidgets('off without a live connection or a signed-in student', (
    tester,
  ) async {
    start(withFeed: false);
    expect(container.read(liveSyncProvider), LiveStatus.off);
    container.dispose();

    start();
    container.read(_account.notifier).set(null);
    await tester.pump();
    expect(container.read(liveSyncProvider), LiveStatus.off);
    expect(feed.canceled, ['student-a']);
    container.dispose();
  });

  testWidgets('signals read the screens again, once per burst', (tester) async {
    start();
    expect(container.read(liveSyncProvider), LiveStatus.connecting);
    feed.send('student-a', LiveSignal.connected);
    await tester.pump();
    expect(container.read(liveSyncProvider), LiveStatus.live);
    // Connecting reads once (whatever changed before it was ready).
    expect(revision(), 1);

    feed
      ..send('student-a', LiveSignal.changed)
      ..send('student-a', LiveSignal.changed)
      ..send('student-a', LiveSignal.changed);
    await tester.pump();
    expect(revision(), 1);
    await tester.pump(LiveSync.debounce);
    expect(revision(), 2);
    container.dispose();
  });

  testWidgets('a lost connection polls until it comes back', (tester) async {
    start();
    feed.send('student-a', LiveSignal.connected);
    await tester.pump();
    final before = revision();
    feed.send('student-a', LiveSignal.lost);
    await tester.pump();
    expect(container.read(liveSyncProvider), LiveStatus.polling);
    await tester.pump(LiveSync.pollEvery);
    expect(revision(), before + 1);
    await tester.pump(LiveSync.pollEvery);
    expect(revision(), before + 2);

    feed.send('student-a', LiveSignal.connected);
    await tester.pump();
    expect(container.read(liveSyncProvider), LiveStatus.live);
    expect(revision(), before + 3);
    // Polling stopped.
    await tester.pump(LiveSync.pollEvery * 3);
    expect(revision(), before + 3);
    container.dispose();
  });

  testWidgets('another account: the old subscription closes first', (
    tester,
  ) async {
    start();
    feed.send('student-a', LiveSignal.connected);
    await tester.pump();
    container.read(_account.notifier).set('student-b');
    await tester.pump();
    // Riverpod runs the pending rebuild outside the test's fake zone; a
    // read runs it now (the app's listener does the same in the app).
    expect(container.read(liveSyncProvider), LiveStatus.connecting);
    expect(feed.canceled, ['student-a']);
    expect(feed.controllers.keys, contains('student-b'));
    final before = revision();
    // A late signal of the previous student changes nothing.
    if (!feed.controllers['student-a']!.isClosed) {
      feed.send('student-a', LiveSignal.changed);
    }
    await tester.pump(LiveSync.debounce * 2);
    expect(revision(), before);
    feed.send('student-b', LiveSignal.changed);
    await tester.pump(LiveSync.debounce);
    expect(revision(), before + 1);
    container.dispose();
  });

  testWidgets('background closes the subscription; return catches up', (
    tester,
  ) async {
    start();
    feed.send('student-a', LiveSignal.connected);
    await tester.pump();
    final before = revision();
    container.read(liveSyncProvider.notifier).setForeground(false);
    await tester.pump();
    expect(container.read(liveSyncProvider), LiveStatus.paused);
    expect(feed.canceled, ['student-a']);
    await tester.pump(LiveSync.pollEvery * 2);
    expect(revision(), before);

    container.read(liveSyncProvider.notifier).setForeground(true);
    await tester.pump();
    expect(revision(), before + 1);
    expect(container.read(liveSyncProvider), LiveStatus.connecting);
    feed.send('student-a', LiveSignal.connected);
    await tester.pump();
    expect(container.read(liveSyncProvider), LiveStatus.live);
    container.dispose();
  });
}
