import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:framesketch_player/features/annotations/models/frame_marker.dart';
import 'package:framesketch_player/features/annotations/widgets/blocking_studio.dart';
import 'package:framesketch_player/features/annotations/models/blocking_document.dart';
import 'package:framesketch_player/features/annotations/models/reference_pose.dart';
import 'package:framesketch_player/features/annotations/models/stroke.dart';
import 'package:framesketch_player/features/annotations/widgets/blocking_painter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const line = Stroke(
    id: 'one',
    tool: DrawingTool.line,
    color: Color(0xfff44336),
    strokeWidth: 80,
    points: [StrokePoint(x: .1, y: .5), StrokePoint(x: .9, y: .5)],
  );
  const base = BlockingLayer('Gesture', locked: true, strokes: [line]);
  test('Editable layers survive a save alongside the imported still', () {
    const pose = ReferencePose(
      kind: ReferencePoseKind.suspension,
      referencePng: 'still',
      blockingPng: 'original',
      drawing: BlockingDocument([base], 'preview'),
    );
    final restored = ReferencePose.fromJson(jsonDecode(jsonEncode(pose)));
    expect(restored.blockingPng, 'original');
    expect(restored.displayBlocking, 'preview');
    expect(restored.drawing!.layers.single.strokes.single, line);
    expect(restored.drawing!.layers.single.locked, isTrue);
    final old = ReferencePose.fromJson(pose.toJson()..remove('drawing'));
    expect(old.displayBlocking, 'original');
  });
  test(
    'PNG preserves aspect and alpha, erasing cannot cut through lower layers',
    () async {
      final top = BlockingLayer(
        'Structure',
        strokes: [
          line.copyWith(color: Colors.blue),
          line.copyWith(
            tool: DrawingTool.eraser,
            strokeWidth: 160,
            points: [const StrokePoint(x: .5, y: .5)],
          ),
        ],
      );
      final data = await BlockingPainter([
        base,
        top,
        base.copyWith(visible: false),
      ]).png(const Size(480, 270), edge: 160);
      final codec = await ui.instantiateImageCodec(data);
      final im = (await codec.getNextFrame()).image;
      expect(im.width, 160);
      expect(im.height, 90);
      final pixels = await im.toByteData();
      int pixel(int x, int y) => pixels!.getUint32(4 * (x + y * im.width));
      expect(pixel(0, 0), 0);
      expect(pixel(80, 45), 0xf44336ff);
      expect(pixel(40, 45), 0x2196f3ff);
      im.dispose();
      codec.dispose();
    },
  );

  testWidgets('Studio reopens a locked layer and switches comparison views', (
    tester,
  ) async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(Colors.black, BlendMode.src);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(480, 270);
    picture.dispose();
    addTearDown(image.dispose);
    const pose = ReferencePose(
      kind: ReferencePoseKind.extension,
      referencePng: 'still',
      drawing: BlockingDocument([base], 'preview'),
    );
    const marker = FrameMarker(
      id: 'x',
      timeMs: 1000,
      label: 'Extension',
      color: Colors.red,
      referencePose: pose,
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: BlockingStudio(
            marker: marker,
            image: image,
            onChanged: (_) => fail('View changes must not edit the drawing'),
          ),
        ),
      ),
    );
    expect(find.text('Layer hidden or locked'), findsOneWidget);
    expect(find.byTooltip('Unlock layer'), findsOneWidget);
    for (final name in [
      'Drawing',
      'Side by side',
      'Reference',
      'Wipe',
      'Flip',
      'Overlay',
    ]) {
      await tester.ensureVisible(find.text(name));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, name))
            .selected,
        isTrue,
      );
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
