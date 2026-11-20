// TEST-ONLY. Not part of the app: nothing under lib/ imports this file, the
// release build never references it, and it is started only by hand with
//
//   flutter run -t tool/launcher_harness/main.dart
//
// See tool/launcher_harness/README.md for what it checks and what it proves.

import 'package:flutter/material.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/launch/external_launcher.dart';
import 'package:thanawia/data/launch/url_launcher_external_launcher.dart';

/// A number in the range reserved for fiction. It is shown in the dialer and
/// nothing else happens: the person would have to press Call themselves.
const harnessNumber = '+12025550100';

/// A made-up address ("Example Street" in "Exampleville"): it matches nothing, so
/// the maps application finds no place. Only the hand-off is being checked.
const harnessAddress = '1 Example Street, Exampleville';

/// A string that exists only in this harness. It is shown on screen, so it is
/// compiled into the harness, and the release check proves it is **absent** from
/// the app's release output (and present in the harness's, as a control).
const harnessMarker = 'THANAWIA_LAUNCHER_HARNESS_MARKER_7f3c91';

void main() =>
    runApp(const HarnessApp(launcher: UrlLauncherExternalLauncher()));

/// A screen of buttons that call the **real** [ExternalLauncher] with fixed
/// fictional inputs and print what the launcher reported. It reads no demo data
/// and no repository, creates no contact channel and no listing, and has no
/// send or call action of its own: Call only shows the dialer, WhatsApp only
/// opens a chat with no text.
class HarnessApp extends StatefulWidget {
  const HarnessApp({required this.launcher, super.key});

  final ExternalLauncher launcher;

  @override
  State<HarnessApp> createState() => _HarnessAppState();
}

class _HarnessAppState extends State<HarnessApp> {
  String _last = 'Nothing tried yet.';

  Future<void> _run(String name, Future<Result<void>> Function() action) async {
    final result = await action();
    if (!mounted) return;
    setState(() {
      _last = '$name: ${result is Ok ? 'opened' : 'failed'}';
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Launcher harness',
      home: Scaffold(
        appBar: AppBar(title: const Text('Launcher harness (test only)')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Fictional number: $harnessNumber. Fictional address: '
                '$harnessAddress. Nothing here places a call or sends a '
                'message.',
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () =>
                    _run('Dialer', () => widget.launcher.dial(harnessNumber)),
                child: const Text('Open the dialer'),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () => _run(
                  'WhatsApp',
                  () => widget.launcher.openWhatsApp(harnessNumber),
                ),
                child: const Text('Open a WhatsApp chat (no message)'),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () => _run(
                  'Directions',
                  () => widget.launcher.openDirections(harnessAddress),
                ),
                child: const Text('Ask for directions'),
              ),
              const SizedBox(height: 24),
              Text('Last result: $_last', key: const Key('harness-result')),
              const SizedBox(height: 24),
              const Text('Marker: $harnessMarker'),
            ],
          ),
        ),
      ),
    );
  }
}
