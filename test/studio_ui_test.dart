import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:framesketch_player/app.dart';
import 'package:framesketch_player/core/models/project_library_entry.dart';
import 'package:framesketch_player/core/theme/app_palette.dart';
import 'package:framesketch_player/features/projects/widgets/project_browser.dart';
import 'package:framesketch_player/features/player/providers/player_provider.dart';
import 'package:framesketch_player/ui/horizontal_tools_strip.dart';
import 'package:framesketch_player/ui/inspector_panel.dart';

class _LoadedPlayer extends PlayerNotifier {
  _LoadedPlayer(super.ref) {
    state = state.copyWith(
      currentVideoPath: 'walk.mp4',
      currentSourceLabel: 'walk.mp4',
    );
  }
}

void main() {
  testWidgets('Focus restores the desktop tools and inspector', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1024, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [playerProvider.overrideWith(_LoadedPlayer.new)],
        child: const FrameSketchPlayerApp(enableAutomaticUpdateChecks: false),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byIcon(Icons.palette_outlined), findsNothing);
    await tester.tap(find.byTooltip('Settings and more'));
    await tester.pumpAndSettle();
    expect(find.text('Theme Manager'), findsOneWidget);
    expect(find.text('Keyboard Shortcuts'), findsOneWidget);
    await tester.tapAt(const Offset(10, 700));
    await tester.pumpAndSettle();
    final panels = [
      find.byType(HorizontalToolsStrip),
      find.byType(InspectorPanel),
    ];
    final counts = panels.map((f) => f.evaluate().length).toList();
    expect(counts, contains(1));
    await tester.tap(find.text('Focus'));
    await tester.pump();
    for (final panel in panels) {
      expect(panel, findsNothing);
    }
    await tester.tap(find.text('Exit focus'));
    await tester.pump();
    expect(panels.map((f) => f.evaluate().length), counts);
    for (final width in [1280.0, 1520.0, 1680.0]) {
      await tester.binding.setSurfaceSize(Size(width, 900));
      await tester.pump();
      expect(find.text('Breakdown'), findsOneWidget);
    }
  });

  testWidgets(
    'Library filters combine with search and Enter opens the result',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 650));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      ProjectLibraryEntry? opened;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.themeData(Brightness.light),
          home: Scaffold(
            body: ProjectBrowser(
              projects: [
                for (final title in ['Walk', 'Jump'])
                  ProjectLibraryEntry(
                    id: title,
                    title: title,
                    sourcePath: title,
                    sourceLabel: title,
                    isPinned: title == 'Walk',
                    youtubeUrl: title == 'Jump'
                        ? 'https://youtu.be/test'
                        : null,
                    updatedAt: DateTime(2025),
                    lastOpenedAt: DateTime(2025),
                  ),
              ],
              isLoading: false,
              onOpenFile: () {},
              onOpenYouTube: () {},
              onOpenProject: (p) => opened = p,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Pinned'));
      await tester.pump();
      expect(find.text('Jump'), findsNothing);
      await tester.enterText(find.byType(TextField), 'jump');
      await tester.pump();
      await tester.tap(find.text('Clear search and filters'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'jump');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      expect(opened?.title, 'Jump');
    },
  );
}
