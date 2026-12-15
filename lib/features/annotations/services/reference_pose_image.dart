import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Store a bounded still so autosave and exported sheets stay lightweight.
Future<String> encodeReferencePoseStill(Uint8List bytes) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (width, height) {
      const maxEdge = 480;
      if (width <= maxEdge && height <= maxEdge) return ui.TargetImageSize();
      return width >= height
          ? ui.TargetImageSize(width: maxEdge)
          : ui.TargetImageSize(height: maxEdge);
    },
  );
  try {
    final frame = await codec.getNextFrame();
    try {
      final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) {
        throw const FormatException('Could not encode the still.');
      }
      return base64Encode(
        png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
      );
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
}
