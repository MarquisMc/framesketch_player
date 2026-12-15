import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme/app_palette.dart';
import '../features/player/providers/player_provider.dart';
import '../features/player/widgets/video_viewport.dart';
import '../features/player/widgets/playback_controls.dart';
import '../features/timeline/widgets/timeline_scrubber.dart';
import '../features/annotations/widgets/drawing_tools_panel.dart';
import '../features/annotations/widgets/annotation_keyframe_timeline.dart';
import '../features/annotations/widgets/reference_breakdown_panel.dart';
import '../features/annotations/providers/annotation_keyframe_timeline_provider.dart';
import '../features/crop/providers/crop_provider.dart';
import '../features/crop/widgets/crop_controls.dart';
import '../features/crop/widgets/export_timeline.dart';
import 'editor_toolbar.dart';
import 'horizontal_tools_strip.dart';
import 'inspector_panel.dart';

// Breakpoints
const double _kMobileBreakpoint = 600;
const double _kTabletBreakpoint = 1024;

/// Adaptive editor scaffold that switches between mobile/tablet/desktop layouts.
class EditorScaffold extends ConsumerStatefulWidget {
  final bool isFullscreen;
  final bool isSaving;
  final bool showInspector;
  final bool showToolsPanel;
  final bool showToolsStrip;
  final Widget projectBrowser;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onToggleInspector;
  final VoidCallback onToggleToolsPanel;
  final VoidCallback onToggleToolsStrip;
  final VoidCallback onOpenFile;
  final VoidCallback onOpenYouTube;
  final VoidCallback onOpenAnnotation;
  final VoidCallback onOpenProjects;
  final VoidCallback onSaveAnnotations;
  final VoidCallback onSaveAnnotationsAs;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenThemeManager;
  final VoidCallback onCheckForUpdates;
  final bool isUpdateAvailable;
  final bool isCheckingForUpdates;
  final ValueChanged<String> onRenameCurrentVideo;
  final VoidCallback onOpenCommandPalette;
  final String commandPaletteShortcutLabel;
  final void Function(String, BuildContext)? onMenuAction;
  final VoidCallback? onToggleCropExportPanel;
  final bool isCropExportPanelOpen;
  final void Function({
    required int startFrame,
    required int endFrame,
    required int step,
    required bool isPng,
  })?
  onExportFrames;

  const EditorScaffold({
    super.key,
    required this.isFullscreen,
    this.isSaving = false,
    required this.showInspector,
    required this.showToolsPanel,
    required this.showToolsStrip,
    required this.projectBrowser,
    required this.onToggleFullscreen,
    required this.onToggleInspector,
    required this.onToggleToolsPanel,
    required this.onToggleToolsStrip,
    required this.onOpenFile,
    required this.onOpenYouTube,
    required this.onOpenAnnotation,
    required this.onOpenProjects,
    required this.onSaveAnnotations,
    required this.onSaveAnnotationsAs,
    required this.onOpenSettings,
    required this.onOpenThemeManager,
    required this.onCheckForUpdates,
    required this.isUpdateAvailable,
    required this.isCheckingForUpdates,
    required this.onRenameCurrentVideo,
    required this.onOpenCommandPalette,
    required this.commandPaletteShortcutLabel,
    this.onMenuAction,
    this.onToggleCropExportPanel,
    this.isCropExportPanelOpen = false,
    this.onExportFrames,
  });

  @override
  ConsumerState<EditorScaffold> createState() => _EditorScaffoldState();
}

class _EditorScaffoldState extends ConsumerState<EditorScaffold> {
  bool _fullscreenControlsHovered = false;
  bool _fullscreenControlsLocked = false;
  bool _showBreakdown = false;
  bool _focusMode = false;

  void _toggleBreakdown() => setState(() => _showBreakdown = !_showBreakdown);

  void _leaveCropWorkspace(bool isCropWorkspaceActive) {
    if (isCropExportPanelOpen) {
      onToggleCropExportPanel?.call();
    } else if (isCropWorkspaceActive) {
      ref.read(cropProvider.notifier).exitCropExportMode();
    }
  }

  void _selectFocusMode(bool isCropWorkspaceActive) {
    if (_focusMode) {
      setState(() => _focusMode = false);
      return;
    }
    _leaveCropWorkspace(isCropWorkspaceActive);
    setState(() {
      _focusMode = true;
      _showBreakdown = false;
    });
  }

  void _selectBreakdownMode(bool isCropWorkspaceActive) {
    if (_showBreakdown) {
      setState(() => _showBreakdown = false);
      return;
    }
    _leaveCropWorkspace(isCropWorkspaceActive);
    setState(() {
      _focusMode = false;
      _showBreakdown = true;
    });
  }

  void _selectCropExportMode() {
    if (isCropExportPanelOpen) {
      onToggleCropExportPanel?.call();
      return;
    }
    setState(() {
      _focusMode = false;
      _showBreakdown = false;
    });
    onToggleCropExportPanel?.call();
  }

  bool get isFullscreen => widget.isFullscreen;
  bool get showInspector => widget.showInspector;
  bool get showToolsPanel => widget.showToolsPanel;
  bool get showToolsStrip => widget.showToolsStrip;
  Widget get projectBrowser => widget.projectBrowser;
  VoidCallback get onToggleFullscreen => widget.onToggleFullscreen;
  VoidCallback get onToggleInspector => widget.onToggleInspector;
  VoidCallback get onToggleToolsPanel => widget.onToggleToolsPanel;
  VoidCallback get onToggleToolsStrip => widget.onToggleToolsStrip;
  VoidCallback get onOpenFile => widget.onOpenFile;
  VoidCallback get onOpenYouTube => widget.onOpenYouTube;
  VoidCallback get onOpenAnnotation => widget.onOpenAnnotation;
  VoidCallback get onOpenProjects => widget.onOpenProjects;
  VoidCallback get onSaveAnnotations => widget.onSaveAnnotations;
  VoidCallback get onSaveAnnotationsAs => widget.onSaveAnnotationsAs;
  VoidCallback get onOpenSettings => widget.onOpenSettings;
  VoidCallback get onOpenThemeManager => widget.onOpenThemeManager;
  VoidCallback get onCheckForUpdates => widget.onCheckForUpdates;
  bool get isUpdateAvailable => widget.isUpdateAvailable;
  bool get isCheckingForUpdates => widget.isCheckingForUpdates;
  ValueChanged<String> get onRenameCurrentVideo => widget.onRenameCurrentVideo;
  VoidCallback get onOpenCommandPalette => widget.onOpenCommandPalette;
  String get commandPaletteShortcutLabel => widget.commandPaletteShortcutLabel;
  void Function(String, BuildContext)? get onMenuAction => widget.onMenuAction;
  VoidCallback? get onToggleCropExportPanel => widget.onToggleCropExportPanel;
  bool get isCropExportPanelOpen => widget.isCropExportPanelOpen;
  void Function({
    required int startFrame,
    required int endFrame,
    required int step,
    required bool isPng,
  })?
  get onExportFrames => widget.onExportFrames;

  static const double _fullscreenControlsHeight = 150;

  bool get _showFullscreenControls =>
      _fullscreenControlsLocked || _fullscreenControlsHovered;

  @override
  void didUpdateWidget(covariant EditorScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isFullscreen) {
      _fullscreenControlsHovered = false;
      _fullscreenControlsLocked = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isFullscreen) {
      return _buildFullscreen(context, ref);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width >= _kTabletBreakpoint) {
          return _buildDesktopLayout(context, ref);
        } else if (width >= _kMobileBreakpoint) {
          return _buildTabletLayout(context, ref);
        } else {
          return _buildMobileLayout(context, ref);
        }
      },
    );
  }

  // ─── Fullscreen ───────────────────────────────────────────────────────────

  Widget _buildFullscreen(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);

    return ColoredBox(
      color: Colors.black,
      child: SafeArea(
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              bottom: _fullscreenControlsLocked ? _fullscreenControlsHeight : 0,
              child: const VideoViewport(showOverlays: true),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: _fullscreenControlsHeight,
              child: MouseRegion(
                onEnter: (_) {
                  if (!_fullscreenControlsHovered) {
                    setState(() => _fullscreenControlsHovered = true);
                  }
                },
                onExit: (_) {
                  if (!_fullscreenControlsLocked) {
                    setState(() => _fullscreenControlsHovered = false);
                  }
                },
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: AnimatedSlide(
                    offset: _showFullscreenControls
                        ? Offset.zero
                        : const Offset(0, 1),
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOut,
                    child: AnimatedOpacity(
                      opacity: _showFullscreenControls ? 1 : 0,
                      duration: const Duration(milliseconds: 120),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: palette.panel.withValues(alpha: 0.96),
                          border: Border(
                            top: BorderSide(color: palette.border),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const TimelineScrubber(
                              showAnnotationTimelineToggle: false,
                            ),
                            Divider(
                              height: 1,
                              thickness: 1,
                              color: palette.border,
                            ),
                            PlaybackControls(
                              isFullscreen: true,
                              onToggleFullscreen: onToggleFullscreen,
                              fullscreenControlsLocked:
                                  _fullscreenControlsLocked,
                              onFullscreenControlsLockedChanged: (locked) {
                                setState(() {
                                  _fullscreenControlsLocked = locked;
                                  _fullscreenControlsHovered = locked;
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProjectBrowserLayout(
    BuildContext context, {
    required bool isDesktop,
  }) {
    final palette = AppPalette.of(context);

    return Column(
      children: [
        EditorToolbar(
          isSaving: widget.isSaving,
          isDesktop: isDesktop,
          isInspectorVisible: showInspector,
          isToolsPanelVisible: showToolsPanel,
          isToolsStripVisible: showToolsStrip,
          onToggleToolsPanel: onToggleToolsPanel,
          onToggleToolsStrip: onToggleToolsStrip,
          onToggleInspector: onToggleInspector,
          onOpenFile: onOpenFile,
          onOpenYouTube: onOpenYouTube,
          onOpenAnnotation: onOpenAnnotation,
          onOpenProjects: onOpenProjects,
          onSaveAnnotations: onSaveAnnotations,
          onSaveAnnotationsAs: onSaveAnnotationsAs,
          onOpenSettings: onOpenSettings,
          onOpenThemeManager: onOpenThemeManager,
          onCheckForUpdates: onCheckForUpdates,
          isUpdateAvailable: isUpdateAvailable,
          isCheckingForUpdates: isCheckingForUpdates,
          onRenameCurrentVideo: onRenameCurrentVideo,
          onOpenCommandPalette: onOpenCommandPalette,
          commandPaletteShortcutLabel: commandPaletteShortcutLabel,
          onToggleCropExportPanel: isDesktop ? onToggleCropExportPanel : null,
          isCropExportPanelOpen: isDesktop && isCropExportPanelOpen,
          onMenuAction: onMenuAction,
        ),
        Divider(height: 1, thickness: 1, color: palette.border),
        Expanded(child: projectBrowser),
      ],
    );
  }

  // ─── Desktop (>1024) ──────────────────────────────────────────────────────

  Widget _buildDesktopLayout(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    final isCropWorkspaceActive = ref.watch(
      cropProvider.select(
        (s) => s.isCropModeActive || s.isCropExportModeActive,
      ),
    );
    final hasLoadedSource = ref.watch(
      playerProvider.select((state) => state.hasLoadedSource),
    );

    if (!hasLoadedSource) {
      return _buildProjectBrowserLayout(context, isDesktop: true);
    }

    final focus =
        _focusMode && !isCropWorkspaceActive && !isCropExportPanelOpen;
    return Column(
      children: [
        // 1) Top toolbar
        EditorToolbar(
          isSaving: widget.isSaving,
          isDesktop: true,
          focusMode: focus,
          onToggleFocus: () => _selectFocusMode(isCropWorkspaceActive),
          isInspectorVisible: showInspector,
          isToolsPanelVisible: showToolsPanel,
          isToolsStripVisible: showToolsStrip,
          onToggleToolsPanel: onToggleToolsPanel,
          onToggleToolsStrip: onToggleToolsStrip,
          onToggleInspector: onToggleInspector,
          onOpenFile: onOpenFile,
          onOpenYouTube: onOpenYouTube,
          onOpenAnnotation: onOpenAnnotation,
          onOpenProjects: onOpenProjects,
          onSaveAnnotations: onSaveAnnotations,
          onSaveAnnotationsAs: onSaveAnnotationsAs,
          onOpenSettings: onOpenSettings,
          onOpenThemeManager: onOpenThemeManager,
          onCheckForUpdates: onCheckForUpdates,
          isUpdateAvailable: isUpdateAvailable,
          isCheckingForUpdates: isCheckingForUpdates,
          onRenameCurrentVideo: onRenameCurrentVideo,
          onOpenCommandPalette: onOpenCommandPalette,
          commandPaletteShortcutLabel: commandPaletteShortcutLabel,
          onToggleCropExportPanel: _selectCropExportMode,
          isCropExportPanelOpen: isCropExportPanelOpen,
          onToggleBreakdown: () => _selectBreakdownMode(isCropWorkspaceActive),
          isBreakdownVisible: _showBreakdown,
          onMenuAction: onMenuAction,
        ),
        Divider(height: 1, thickness: 1, color: palette.border),

        if (!focus && showToolsStrip && !isCropWorkspaceActive) ...[
          const HorizontalToolsStrip(),
          Divider(height: 1, thickness: 1, color: palette.border),
        ],

        // 2) Main content row: left tools | canvas | right inspector
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left: drawing tools panel (fixed width, scrollable internally)
              if (!focus && showToolsPanel && !isCropWorkspaceActive) ...[
                const SizedBox(width: 240, child: DrawingToolsPanel()),
                VerticalDivider(width: 1, thickness: 1, color: palette.border),
              ],

              // Center: canvas
              Expanded(
                child: VideoViewport(
                  showOverlays: true,
                  breakdown: !focus && _showBreakdown && !isCropWorkspaceActive,
                ),
              ),

              if (!focus &&
                  !isCropWorkspaceActive &&
                  (showInspector || _showBreakdown)) ...[
                VerticalDivider(width: 1, thickness: 1, color: palette.border),
                if (_showBreakdown)
                  SizedBox(
                    width: 288,
                    child: ReferenceBreakdownPanel(onClose: _toggleBreakdown),
                  )
                else
                  const SizedBox(width: 220, child: InspectorPanel()),
              ],

              if (isCropExportPanelOpen) ...[
                VerticalDivider(width: 1, thickness: 1, color: palette.border),
                SizedBox(
                  width: 280,
                  child: CropExportPanel(
                    onClose: onToggleCropExportPanel!,
                    onExportFrames: onExportFrames,
                  ),
                ),
              ],
            ],
          ),
        ),

        Divider(height: 1, thickness: 1, color: palette.border),
        _buildBottomControls(context, ref),
      ],
    );
  }

  // ─── Tablet (600–1024) ────────────────────────────────────────────────────

  Widget _buildTabletLayout(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    final isCropWorkspaceActive = ref.watch(
      cropProvider.select(
        (s) => s.isCropModeActive || s.isCropExportModeActive,
      ),
    );
    final hasLoadedSource = ref.watch(
      playerProvider.select((state) => state.hasLoadedSource),
    );

    if (!hasLoadedSource) {
      return _buildProjectBrowserLayout(context, isDesktop: false);
    }

    return Column(
      children: [
        EditorToolbar(
          isSaving: widget.isSaving,
          isDesktop: false,
          isInspectorVisible: showInspector,
          isToolsPanelVisible: showToolsPanel,
          isToolsStripVisible: showToolsStrip,
          onToggleToolsPanel: onToggleToolsPanel,
          onToggleToolsStrip: onToggleToolsStrip,
          onToggleInspector: onToggleInspector,
          onOpenFile: onOpenFile,
          onOpenYouTube: onOpenYouTube,
          onOpenAnnotation: onOpenAnnotation,
          onOpenProjects: onOpenProjects,
          onSaveAnnotations: onSaveAnnotations,
          onSaveAnnotationsAs: onSaveAnnotationsAs,
          onOpenSettings: onOpenSettings,
          onOpenThemeManager: onOpenThemeManager,
          onCheckForUpdates: onCheckForUpdates,
          isUpdateAvailable: isUpdateAvailable,
          isCheckingForUpdates: isCheckingForUpdates,
          onRenameCurrentVideo: onRenameCurrentVideo,
          onOpenCommandPalette: onOpenCommandPalette,
          commandPaletteShortcutLabel: commandPaletteShortcutLabel,
          onToggleCropExportPanel: null,
          isCropExportPanelOpen: false,
          onToggleBreakdown: isCropWorkspaceActive ? null : _toggleBreakdown,
          isBreakdownVisible: _showBreakdown,
          onMenuAction: onMenuAction,
        ),
        Divider(height: 1, thickness: 1, color: palette.border),

        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Compact tools column (icon-only, narrower)
              if (!isCropWorkspaceActive) ...[
                const _CompactToolsStrip(),
                VerticalDivider(width: 1, thickness: 1, color: palette.border),
              ],

              // Canvas
              Expanded(
                child: VideoViewport(
                  showOverlays: true,
                  breakdown: _showBreakdown && !isCropWorkspaceActive,
                ),
              ),
              if (_showBreakdown && !isCropWorkspaceActive) ...[
                VerticalDivider(width: 1, thickness: 1, color: palette.border),
                SizedBox(
                  width: 254,
                  child: ReferenceBreakdownPanel(onClose: _toggleBreakdown),
                ),
              ],
            ],
          ),
        ),

        Divider(height: 1, thickness: 1, color: palette.border),
        _buildBottomControls(context, ref),
      ],
    );
  }

  // ─── Mobile (<600) ────────────────────────────────────────────────────────

  Widget _buildMobileLayout(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    final hasLoadedSource = ref.watch(
      playerProvider.select((state) => state.hasLoadedSource),
    );

    if (!hasLoadedSource) {
      return _buildProjectBrowserLayout(context, isDesktop: false);
    }

    return Column(
      children: [
        // Compact top bar (no labels, just icons + menu)
        EditorToolbar(
          isSaving: widget.isSaving,
          isDesktop: false,
          isInspectorVisible: showInspector,
          isToolsPanelVisible: showToolsPanel,
          isToolsStripVisible: showToolsStrip,
          onToggleToolsPanel: onToggleToolsPanel,
          onToggleToolsStrip: onToggleToolsStrip,
          onToggleInspector: onToggleInspector,
          onOpenFile: onOpenFile,
          onOpenYouTube: onOpenYouTube,
          onOpenAnnotation: onOpenAnnotation,
          onOpenProjects: onOpenProjects,
          onSaveAnnotations: onSaveAnnotations,
          onSaveAnnotationsAs: onSaveAnnotationsAs,
          onOpenSettings: onOpenSettings,
          onOpenThemeManager: onOpenThemeManager,
          onCheckForUpdates: onCheckForUpdates,
          isUpdateAvailable: isUpdateAvailable,
          isCheckingForUpdates: isCheckingForUpdates,
          onRenameCurrentVideo: onRenameCurrentVideo,
          onOpenCommandPalette: onOpenCommandPalette,
          commandPaletteShortcutLabel: commandPaletteShortcutLabel,
          onToggleCropExportPanel: null,
          isCropExportPanelOpen: false,
          onToggleBreakdown: _toggleBreakdown,
          isBreakdownVisible: _showBreakdown,
          onMenuAction: onMenuAction,
        ),
        Divider(height: 1, thickness: 1, color: palette.border),

        // Canvas (most of the screen)
        Expanded(
          child: VideoViewport(showOverlays: true, breakdown: _showBreakdown),
        ),
        if (_showBreakdown)
          Expanded(child: ReferenceBreakdownPanel(onClose: _toggleBreakdown)),

        Divider(height: 1, thickness: 1, color: palette.border),
        _buildBottomControls(context, ref),
      ],
    );
  }

  Widget _buildBottomControls(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    final showAnnotationTimeline = ref.watch(
      annotationKeyframeTimelineVisibleProvider,
    );
    final isCropExportModeActive = ref.watch(
      cropProvider.select((state) => state.isCropExportModeActive),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isCropExportModeActive)
          const ExportTimeline()
        else ...[
          if (_showBreakdown &&
              !ref.watch(cropProvider.select((s) => s.isCropModeActive)))
            const PoseFilmstrip(),
          if (showAnnotationTimeline) const AnnotationKeyframeTimeline(),
          TimelineScrubber(showAnnotationTimelineToggle: true),
        ],
        Divider(height: 1, thickness: 1, color: palette.border),
        PlaybackControls(
          isFullscreen: false,
          onToggleFullscreen: onToggleFullscreen,
        ),
      ],
    );
  }
}

/// Thin icon-only tools strip for tablet layout.
class _CompactToolsStrip extends StatelessWidget {
  const _CompactToolsStrip();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      width: 56,
      color: palette.panel,
      alignment: Alignment.topCenter,
      child: IconButton(
        tooltip: 'Annotation Tools',
        icon: const Icon(Icons.draw_outlined),
        onPressed: () => showDialog<void>(
          context: context,
          builder: (_) => const Dialog(
            alignment: Alignment.centerLeft,
            insetPadding: EdgeInsets.all(12),
            child: DrawingToolsPanel(),
          ),
        ),
      ),
    );
  }
}
