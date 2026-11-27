import 'dart:async';
import 'dart:js_interop';

import 'package:thanawia_center_dashboard/data/center_team_repository.dart';
import 'package:web/web.dart' as web;

/// The browser's file dialog, limited to the images the center-photos bucket
/// accepts. Imported only by main.dart (tests run on the VM and use a fake).
final class BrowserImagePicker implements ImageFilePicker {
  const BrowserImagePicker();

  static const accepted = ['image/jpeg', 'image/png', 'image/webp'];

  @override
  Future<PickedImage?> pick() {
    final done = Completer<PickedImage?>();
    final input = web.HTMLInputElement()
      ..type = 'file'
      ..accept = accepted.join(',');
    void finish(PickedImage? image) {
      if (!done.isCompleted) done.complete(image);
    }

    input.oncancel = ((web.Event _) => finish(null)).toJS;
    input.onchange = ((web.Event _) {
      final file = input.files?.item(0);
      if (file == null) return finish(null);
      final reader = web.FileReader();
      reader.onload = ((web.Event _) {
        final result = reader.result;
        if (result == null) return finish(null);
        finish(
          PickedImage(
            bytes: (result as JSArrayBuffer).toDart.asUint8List(),
            name: file.name,
            contentType: file.type,
          ),
        );
      }).toJS;
      reader.onerror = ((web.Event _) => finish(null)).toJS;
      reader.readAsArrayBuffer(file);
    }).toJS;
    input.click();
    return done.future;
  }
}
