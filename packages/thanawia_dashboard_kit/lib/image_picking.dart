import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// An image the user chose, ready to upload.
final class PickedImage {
  const PickedImage({
    required this.bytes,
    required this.name,
    required this.contentType,
  });

  final Uint8List bytes;
  final String name;
  final String contentType;
}

/// Chooses an image file (the browser's file dialog in a dashboard; a fake in
/// tests).
abstract interface class ImageFilePicker {
  Future<PickedImage?> pick();
}

final imageFilePickerProvider = Provider<ImageFilePicker>(
  (ref) => throw UnimplementedError(
    'imageFilePickerProvider must be overridden in main.dart or in the test.',
  ),
);

/// The file extension the photo buckets accept for [contentType].
String imageExtension(String contentType) => switch (contentType) {
  'image/png' => 'png',
  'image/webp' => 'webp',
  _ => 'jpg',
};
