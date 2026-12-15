import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../models/blocking_document.dart';
import '../models/stroke.dart';

const studioPaper = Color(0xff14202e);

/// One renderer for the canvas, the study sheet preview and full-size PNGs.
class BlockingPainter extends CustomPainter {
  const BlockingPainter(this.layers, {this.draft, this.active = 0});
  final List<BlockingLayer> layers;
  final Stroke? draft;
  final int active;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);
    for (var i = 0; i < layers.length; i++) {
      final layer = layers[i];
      if (!layer.visible || layer.opacity == 0) continue;
      // Erasing only clears the current layer, never the video or lower layers.
      canvas.saveLayer(
        rect,
        Paint()..color = Colors.white.withValues(alpha: layer.opacity),
      );
      for (final stroke in layer.strokes) {
        _draw(canvas, size, stroke);
      }
      if (i == active && draft != null) _draw(canvas, size, draft!);
      canvas.restore();
    }
    canvas.restore();
  }

  void _draw(Canvas canvas, Size size, Stroke s) {
    if (s.points.isEmpty) return;
    Offset at(StrokePoint p) => Offset(p.x * size.width, p.y * size.height);
    final a = at(s.points.first), b = at(s.points.last);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.strokeWidth * size.longestSide / 960
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = s.color;
    if (s.tool == DrawingTool.eraser) paint.blendMode = BlendMode.clear;
    if (s.points.length == 1) {
      canvas.drawCircle(
        a,
        paint.strokeWidth / 2,
        paint..style = PaintingStyle.fill,
      );
    } else if (s.tool == DrawingTool.line) {
      canvas.drawLine(a, b, paint);
    } else if (s.tool == DrawingTool.circle) {
      canvas.drawOval(Rect.fromPoints(a, b), paint);
    } else if (s.tool == DrawingTool.rectangle) {
      canvas.drawRect(Rect.fromPoints(a, b), paint);
    } else {
      final path = Path()..moveTo(a.dx, a.dy);
      for (var i = 1; i < s.points.length - 1; i++) {
        final p = at(s.points[i]), mid = (p + at(s.points[i + 1])) / 2;
        path.quadraticBezierTo(p.dx, p.dy, mid.dx, mid.dy);
      }
      canvas.drawPath(path..lineTo(b.dx, b.dy), paint);
    }
  }

  @override
  bool shouldRepaint(BlockingPainter old) =>
      old.layers != layers || old.draft != draft || old.active != active;

  Future<Uint8List> png(
    Size source, {
    int edge = 1920,
    ui.Image? reference,
    bool paper = false,
  }) async {
    final scaled = source * (edge / source.longestSide);
    final size = Size(
      scaled.width.roundToDouble().clamp(1.0, edge.toDouble()),
      scaled.height.roundToDouble().clamp(1.0, edge.toDouble()),
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    if (paper) canvas.drawColor(studioPaper, BlendMode.src);
    if (reference != null) {
      canvas.drawImageRect(
        reference,
        Offset.zero & source,
        Offset.zero & size,
        Paint()..filterQuality = FilterQuality.high,
      );
    }
    paint(canvas, size);
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        if (bytes == null) throw StateError('PNG encoding failed');
        return bytes.buffer.asUint8List(
          bytes.offsetInBytes,
          bytes.lengthInBytes,
        );
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }
}
