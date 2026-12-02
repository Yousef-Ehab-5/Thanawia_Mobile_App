import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A camera that reads QR codes. In the browser it is the device camera with a
/// decoder (`lib/ui/browser_qr_scanner.dart`); tests use a fake. The scanner
/// only READS text: whether a ticket is valid is decided by the server.
abstract interface class QrScanner {
  /// A preview of the camera. [onCode] gets the text of every QR code the
  /// camera reads (the same code may arrive many times: the caller ignores
  /// repeats). [onProblem] tells in words why the camera cannot be used (no
  /// permission, no camera, not a secure page).
  Widget view({
    required void Function(String code) onCode,
    required void Function(String message) onProblem,
  });
}

/// Overridden in `main.dart` (browser camera) and in tests.
final qrScannerProvider = Provider<QrScanner>(
  (ref) => throw UnimplementedError(
    'qrScannerProvider must be overridden in main.dart or in the test.',
  ),
);
