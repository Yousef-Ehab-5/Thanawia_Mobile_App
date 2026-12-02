// A developer harness, not part of the dashboard: it shows only the browser
// camera scanner and writes whatever it reads into the page title, so a test
// browser with a synthetic camera device can prove the real pipeline
// (getUserMedia, the vendored jsQR decoder, the dashboard's own scanner class)
// without signing in or touching any server.
//
//   flutter build web -t tool/camera_harness.dart --output build/camera_harness
//
// See docs/testing/qr-attendance-manual-test-guide.md ("camera pipeline").
import 'package:flutter/material.dart';
import 'package:thanawia_center_dashboard/ui/browser_qr_scanner.dart';
import 'package:web/web.dart' as web;

void main() {
  runApp(const _Harness());
}

class _Harness extends StatefulWidget {
  const _Harness();

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  final _scanner = BrowserQrScanner();
  String _status = 'starting';

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            SizedBox(
              height: 360,
              child: _scanner.view(
                onCode: (code) {
                  web.document.title = 'DECODED:$code';
                  setState(() => _status = 'decoded ${code.length} characters');
                },
                onProblem: (message) {
                  web.document.title = 'PROBLEM:$message';
                  setState(() => _status = message);
                },
              ),
            ),
            Text(_status),
          ],
        ),
      ),
    );
  }
}
