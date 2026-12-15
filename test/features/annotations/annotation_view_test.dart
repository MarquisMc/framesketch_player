import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framesketch_player/features/annotations/providers/annotation_provider.dart';
import 'package:framesketch_player/features/annotations/providers/annotation_view_provider.dart';
import 'package:framesketch_player/features/annotations/widgets/drawing_tools_panel.dart';
import 'package:framesketch_player/features/player/providers/player_provider.dart';
import 'package:framesketch_player/features/player/widgets/playback_controls.dart';

class _Player extends PlayerNotifier {
  _Player(super.ref);
  void open(String path) => state = state.copyWith(currentVideoPath: path);
  void advance() =>
      state = state.copyWith(position: const Duration(seconds: 1));
}

void main() {
  testWidgets(
    'Opacity and visibility are independent view settings for each video',
    (tester) async {
      final container = ProviderContainer(
        overrides: [playerProvider.overrideWith(_Player.new)],
      );
      addTearDown(container.dispose);
      final player = container.read(playerProvider.notifier) as _Player;
      player.open('first.mp4');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  Expanded(
                    child: SizedBox(width: 240, child: DrawingToolsPanel()),
                  ),
                  PlaybackControls(),
                ],
              ),
            ),
          ),
        ),
      );
      final initial = container.read(annotationProvider);
      expect(find.text('100%'), findsOneWidget);
      final slider = find.descendant(
        of: find.byType(PlaybackControls),
        matching: find.byKey(const ValueKey('video-opacity')),
      );
      await tester.tap(slider);
      await tester.pumpAndSettle();
      expect(find.text('50%'), findsOneWidget);
      expect(container.read(annotationsVisibleProvider), isTrue);
      await tester.tap(find.byTooltip('Hide annotations'));
      await tester.pumpAndSettle();
      expect(container.read(annotationsVisibleProvider), isFalse);
      expect(find.text('Annotations hidden'), findsOneWidget);
      player.advance();
      await tester.pump();
      expect(container.read(videoOpacityProvider), .5);
      await tester.tap(find.byTooltip('Show annotations'));
      await tester.pumpAndSettle();
      expect(container.read(annotationsVisibleProvider), isTrue);
      expect(container.read(annotationProvider), same(initial));
      await tester.tap(find.byTooltip('Hide annotations'));
      await tester.pump();
      player.open('second.mp4');
      await tester.pumpAndSettle();
      expect(container.read(videoOpacityProvider), 1);
      expect(container.read(annotationsVisibleProvider), isTrue);
    },
  );
}
