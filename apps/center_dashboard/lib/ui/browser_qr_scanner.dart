import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:thanawia_center_dashboard/features/attendance/ticket_scanner.dart';
import 'package:web/web.dart' as web;

/// The browser's camera with the jsQR decoder (`web/vendor/jsQR.js`, Apache-2.0,
/// vendored and loaded from `index.html`: no code is fetched at run time).
/// Needs a secure page (HTTPS or localhost) and the user's permission. It reads
/// text only; the server decides whether a ticket is valid.
///
/// Imported only from `main.dart`; tests use a fake [QrScanner].
final class BrowserQrScanner implements QrScanner {
  BrowserQrScanner();

  var _serial = 0;

  @override
  Widget view({
    required void Function(String code) onCode,
    required void Function(String message) onProblem,
  }) {
    final viewType = 'thanawia-qr-camera-${_serial++}';
    final camera = _Camera(onCode: onCode, onProblem: onProblem);
    ui_web.platformViewRegistry.registerViewFactory(
      viewType,
      (int id) => camera.element,
    );
    return _CameraWidget(viewType: viewType, camera: camera);
  }
}

class _CameraWidget extends StatefulWidget {
  const _CameraWidget({required this.viewType, required this.camera});

  final String viewType;
  final _Camera camera;

  @override
  State<_CameraWidget> createState() => _CameraWidgetState();
}

class _CameraWidgetState extends State<_CameraWidget> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.camera.start());
  }

  @override
  void dispose() {
    widget.camera.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      HtmlElementView(viewType: widget.viewType);
}

/// One camera session: the video element, the stream and the read loop.
class _Camera {
  _Camera({required this.onCode, required this.onProblem}) {
    element = (web.document.createElement('video') as web.HTMLVideoElement)
      ..autoplay = true
      ..muted = true
      ..setAttribute('playsinline', 'true')
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'cover'
      ..style.backgroundColor = '#142B4A';
  }

  final void Function(String code) onCode;
  final void Function(String message) onProblem;
  late final web.HTMLVideoElement element;
  web.MediaStream? _stream;
  Timer? _loop;
  bool _stopped = false;
  final web.HTMLCanvasElement _canvas =
      web.document.createElement('canvas') as web.HTMLCanvasElement;

  Future<void> start() async {
    if (!globalContext.has('jsQR')) {
      onProblem('The QR reader could not be loaded.');
      return;
    }
    try {
      final stream = await web.window.navigator.mediaDevices
          .getUserMedia(
            web.MediaStreamConstraints(
              video: {
                'facingMode': 'environment',
                'width': {'ideal': 960},
              }.jsify()!,
            ),
          )
          .toDart;
      if (_stopped) {
        _release(stream);
        return;
      }
      _stream = stream;
      element.srcObject = stream;
      await element.play().toDart;
      _loop = Timer.periodic(const Duration(milliseconds: 250), (_) => _read());
    } on Object {
      onProblem(
        'The camera could not be opened. Allow camera access for this page, '
        'or use a device with a camera.',
      );
    }
  }

  void _read() {
    if (_stopped || element.videoWidth == 0 || element.videoHeight == 0) {
      return;
    }
    // Downscale: a wide frame is slow to decode and gains nothing.
    final scale = element.videoWidth > 640 ? 640 / element.videoWidth : 1.0;
    final w = (element.videoWidth * scale).round();
    final h = (element.videoHeight * scale).round();
    _canvas
      ..width = w
      ..height = h;
    final ctx =
        _canvas.getContext('2d', {'willReadFrequently': true}.jsify())
            as web.CanvasRenderingContext2D;
    ctx.drawImage(element, 0, 0, w, h);
    final image = ctx.getImageData(0, 0, w, h);
    final found = globalContext.callMethod<JSAny?>(
      'jsQR'.toJS,
      image.data,
      w.toJS,
      h.toJS,
    );
    if (found == null || found.isUndefinedOrNull) return;
    final text = (found as JSObject).getProperty<JSString?>('data'.toJS);
    final code = text?.toDart;
    if (code != null && code.isNotEmpty) onCode(code);
  }

  void stop() {
    _stopped = true;
    _loop?.cancel();
    final s = _stream;
    _stream = null;
    if (s != null) _release(s);
    element.srcObject = null;
  }

  void _release(web.MediaStream stream) {
    for (final t in stream.getTracks().toDart) {
      t.stop();
    }
  }
}
