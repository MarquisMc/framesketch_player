import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'dart:io' show Platform;
import '../core/theme/app_palette.dart';
import 'overlays/auto_save_indicator.dart';
import '../core/theme/theme_provider.dart';
import '../features/player/providers/player_provider.dart';
import '../features/crop/providers/crop_provider.dart';

/// Top editor toolbar — branding, file menu, view toggles.
class EditorToolbar extends ConsumerWidget {
  final bool isDesktop;
  final bool isSaving;
  final bool focusMode;
  final VoidCallback? onToggleFocus;
  final bool isInspectorVisible;
  final bool isToolsPanelVisible;
  final bool isToolsStripVisible;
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

  final VoidCallback? onToggleCropExportPanel;
  final bool isCropExportPanelOpen;
  final VoidCallback? onToggleBreakdown;
  final bool isBreakdownVisible;

  /// Called with the action string 'register' | 'unregister' | 'check'
  final void Function(String, BuildContext)? onMenuAction;

  const EditorToolbar({
    super.key,
    required this.isDesktop,
    this.isSaving = false,
    this.focusMode = false,
    this.onToggleFocus,
    required this.isInspectorVisible,
    required this.isToolsPanelVisible,
    required this.isToolsStripVisible,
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
    this.onToggleCropExportPanel,
    this.isCropExportPanelOpen = false,
    this.onToggleBreakdown,
    this.isBreakdownVisible = false,
    this.onMenuAction,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    final themeState = ref.watch(themeControllerProvider);
    final themeController = ref.read(themeControllerProvider.notifier);
    final hasVideoLoaded = ref.watch(
      playerProvider.select((s) => s.hasLoadedSource),
    );
    final isCropModeActive = ref.watch(
      cropProvider.select(
        (state) => state.isCropModeActive || state.isCropExportModeActive,
      ),
    );
    final sourceLabel = ref.watch(
      playerProvider.select(
        (s) => (s.currentDisplayLabel?.trim().isNotEmpty ?? false)
            ? s.currentDisplayLabel
            : s.currentSourceLabel,
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final compact = width < 1280;
        final toolbar = Container(
          height: 50,
          color: palette.panel,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              // ── Branding ──────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSaving)
                      const AutoSaveIndicator()
                    else
                      SvgPicture.asset(
                        'assets/Images/frame-sketch-icon-light.svg',
                        width: 30,
                        height: 30,
                        colorFilter: ColorFilter.mode(
                          palette.accent,
                          BlendMode.srcIn,
                        ),
                      ),
                    if (isDesktop && (!hasVideoLoaded || !compact)) ...[
                      const SizedBox(width: 6),
                      Text(
                        'FrameSketch',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              _Sep(),

              // ── File dropdown menu ─────────────────────────────────────
              _FileMenuButton(
                hasVideoLoaded: hasVideoLoaded,
                onOpenFile: onOpenFile,
                onOpenYouTube: onOpenYouTube,
                onOpenAnnotation: onOpenAnnotation,
                onOpenProjects: onOpenProjects,
                onSaveAnnotations: onSaveAnnotations,
                onSaveAnnotationsAs: onSaveAnnotationsAs,
              ),

              if (hasVideoLoaded && !focusMode) ...[
                _Sep(),

                // ── Tools dropdown-style toggle ────────────────────────────
                _ToolsStripToggle(
                  isToolsStripVisible: isToolsStripVisible,
                  onToggleToolsStrip: onToggleToolsStrip,
                  palette: palette,
                ),
                if (isDesktop)
                  _Btn(
                    icon: isToolsPanelVisible
                        ? Icons.view_sidebar
                        : Icons.view_sidebar_outlined,
                    tooltip: isToolsPanelVisible
                        ? 'Hide Tools Panel'
                        : 'Show Tools Panel',
                    onPressed: onToggleToolsPanel,
                  ),

                _Sep(),
              ],
              // ── Source label (fills available space) ──────────────────
              Expanded(
                child: hasVideoLoaded && sourceLabel != null && isDesktop
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: _EditableSourceLabel(
                          label: _shortenLabel(sourceLabel),
                          onRename: onRenameCurrentVideo,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),

              if (isDesktop && onToggleFocus != null) ...[
                _Sep(),
                _WorkspaceModeSwitcher(
                  compact: compact,
                  focusMode: focusMode,
                  isBreakdownVisible: isBreakdownVisible,
                  isCropModeActive: isCropModeActive || isCropExportPanelOpen,
                  onToggleFocus: onToggleFocus!,
                  onToggleBreakdown: onToggleBreakdown,
                  onToggleCropExport: hasVideoLoaded
                      ? onToggleCropExportPanel
                      : null,
                ),
                _Sep(),
              ] else ...[
                if (onToggleFocus != null)
                  TextButton.icon(
                    onPressed: onToggleFocus,
                    style: focusMode
                        ? TextButton.styleFrom(
                            backgroundColor: palette.accentSoft,
                          )
                        : null,
                    icon: Icon(
                      focusMode
                          ? Icons.close_fullscreen
                          : Icons.center_focus_strong,
                      size: 17,
                    ),
                    label: Text(focusMode ? 'Exit focus' : 'Focus'),
                  ),
                if (!focusMode && onToggleBreakdown != null)
                  _Btn(
                    icon: Icons.photo_library_outlined,
                    tooltip: 'Animation Breakdown',
                    onPressed: onToggleBreakdown!,
                  ),
                if (hasVideoLoaded && onToggleCropExportPanel != null)
                  _Btn(
                    icon: Icons.crop,
                    tooltip: isCropExportPanelOpen
                        ? 'Close Crop & Export (C)'
                        : 'Crop & Export (C)',
                    onPressed: onToggleCropExportPanel,
                  ),
              ],

              // ── Right: command palette and view toggles ──────────────
              _Btn(
                icon: Icons.search,
                tooltip: _commandPaletteTooltip(commandPaletteShortcutLabel),
                onPressed: onOpenCommandPalette,
              ),
              if (hasVideoLoaded && isDesktop && !focusMode)
                _Btn(
                  icon: isInspectorVisible
                      ? Icons.visibility
                      : Icons.visibility_off,
                  tooltip: isInspectorVisible
                      ? 'Hide Inspector'
                      : 'Show Inspector',
                  onPressed: onToggleInspector,
                ),

              _Btn(
                icon: isCheckingForUpdates
                    ? Icons.sync
                    : Icons.system_update_alt,
                tooltip: isCheckingForUpdates
                    ? 'Checking for updates...'
                    : isUpdateAvailable
                    ? 'Update available — click to review the TL;DR'
                    : 'Check for updates',
                onPressed: isCheckingForUpdates ? null : onCheckForUpdates,
                showBadge: isUpdateAvailable,
              ),

              PopupMenuButton<VoidCallback>(
                tooltip: 'Settings and more',
                position: PopupMenuPosition.under,
                icon: const Icon(Icons.settings_outlined, size: 19),
                onSelected: (action) => action(),
                itemBuilder: (_) => [
                  _setting(
                    themeState.mode == ThemeMode.dark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                    themeState.mode == ThemeMode.dark
                        ? 'Switch to Light Mode'
                        : 'Switch to Dark Mode',
                    themeController.toggleThemeMode,
                  ),
                  _setting(
                    Icons.palette_outlined,
                    'Theme Manager',
                    onOpenThemeManager,
                  ),
                  _setting(
                    Icons.keyboard_outlined,
                    'Keyboard Shortcuts',
                    onOpenSettings,
                  ),
                  if (Platform.isWindows && onMenuAction != null) ...[
                    const PopupMenuDivider(),
                    _setting(
                      Icons.check_circle_outline,
                      'Register File Associations',
                      () => onMenuAction!('register', context),
                    ),
                    _setting(
                      Icons.cancel_outlined,
                      'Remove File Associations',
                      () => onMenuAction!('unregister', context),
                    ),
                    _setting(
                      Icons.info_outline,
                      'Check Registration Status',
                      () => onMenuAction!('check', context),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
        final minWidth = hasVideoLoaded ? 640.0 : 400.0;
        if (width >= minWidth) return toolbar;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: minWidth, child: toolbar),
        );
      },
    );
  }

  static String _shortenLabel(String label) {
    final segments = label.replaceAll('\\', '/').split('/');
    if (segments.length > 1) return segments.last;
    return label;
  }

  static String _commandPaletteTooltip(String shortcut) {
    return 'Command Palette ($shortcut)';
  }
}

// ─── File dropdown button ─────────────────────────────────────────────────────

class _ToolsStripToggle extends StatelessWidget {
  final bool isToolsStripVisible;
  final VoidCallback onToggleToolsStrip;
  final AppPalette palette;

  const _ToolsStripToggle({
    required this.isToolsStripVisible,
    required this.onToggleToolsStrip,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: isToolsStripVisible ? 'Hide Tools Strip' : 'Show Tools Strip',
      waitDuration: const Duration(milliseconds: 600),
      child: InkWell(
        onTap: onToggleToolsStrip,
        borderRadius: BorderRadius.circular(6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
          constraints: const BoxConstraints(minHeight: 32),
          decoration: BoxDecoration(
            color: isToolsStripVisible
                ? palette.accentSoft
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.brush_outlined,
                size: 15,
                color: isToolsStripVisible
                    ? palette.accentBright
                    : palette.textSecondary,
              ),
              const SizedBox(width: 5),
              Text(
                'Tools',
                style: TextStyle(
                  color: isToolsStripVisible
                      ? palette.accentBright
                      : palette.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 3),
              AnimatedRotation(
                turns: isToolsStripVisible ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 150),
                child: Icon(
                  Icons.expand_more,
                  size: 14,
                  color: isToolsStripVisible
                      ? palette.accentBright
                      : palette.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FileMenuButton extends StatefulWidget {
  final bool hasVideoLoaded;
  final VoidCallback onOpenFile;
  final VoidCallback onOpenYouTube;
  final VoidCallback onOpenAnnotation;
  final VoidCallback onOpenProjects;
  final VoidCallback onSaveAnnotations;
  final VoidCallback onSaveAnnotationsAs;

  const _FileMenuButton({
    required this.hasVideoLoaded,
    required this.onOpenFile,
    required this.onOpenYouTube,
    required this.onOpenAnnotation,
    required this.onOpenProjects,
    required this.onSaveAnnotations,
    required this.onSaveAnnotationsAs,
  });

  @override
  State<_FileMenuButton> createState() => _FileMenuButtonState();
}

class _FileMenuButtonState extends State<_FileMenuButton> {
  bool _isOpen = false;

  void _openMenu(BuildContext context) async {
    final palette = AppPalette.of(context);
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;

    final offset = box.localToGlobal(Offset.zero);
    final menuTop = offset.dy + box.size.height + 2;
    final menuLeft = offset.dx;

    setState(() => _isOpen = true);

    await showMenu<_FileAction>(
      context: context,
      position: RelativeRect.fromLTRB(
        menuLeft,
        menuTop,
        menuLeft + 200,
        menuTop,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      elevation: 8,
      items: [
        // ── Open section ──────────────────────────────
        _menuHeader('Open', palette),
        _menuItem(
          action: _FileAction.openVideo,
          icon: Icons.folder_open_outlined,
          label: 'Open Video',
          shortcut: 'Ctrl+O',
          palette: palette,
        ),
        _menuItem(
          action: _FileAction.openYouTube,
          icon: Icons.smart_display_outlined,
          label: 'Open YouTube URL',
          palette: palette,
        ),
        _menuItem(
          action: _FileAction.openAnnotation,
          icon: Icons.data_object_outlined,
          label: 'Open Annotation File',
          palette: palette,
        ),
        // ── Projects section ──────────────────────────
        _menuDivider(),
        _menuHeader('Projects', palette),
        _menuItem(
          action: _FileAction.browseProjects,
          icon: Icons.grid_view_outlined,
          label: 'Browse Projects',
          palette: palette,
        ),
        // ── Save section ──────────────────────────────
        _menuDivider(),
        _menuHeader('Save', palette),
        _menuItem(
          action: _FileAction.saveAnnotations,
          icon: Icons.save_outlined,
          label: 'Save',
          shortcut: 'Ctrl+S',
          enabled: widget.hasVideoLoaded,
          palette: palette,
        ),
        _menuItem(
          action: _FileAction.saveAnnotationsAs,
          icon: Icons.save_as_outlined,
          label: 'Save As\u2026',
          enabled: widget.hasVideoLoaded,
          palette: palette,
        ),
      ],
    ).then((action) {
      if (!mounted) return;
      setState(() => _isOpen = false);
      if (action == null) return;
      switch (action) {
        case _FileAction.openVideo:
          widget.onOpenFile();
        case _FileAction.openYouTube:
          widget.onOpenYouTube();
        case _FileAction.openAnnotation:
          widget.onOpenAnnotation();
        case _FileAction.browseProjects:
          widget.onOpenProjects();
        case _FileAction.saveAnnotations:
          widget.onSaveAnnotations();
        case _FileAction.saveAnnotationsAs:
          widget.onSaveAnnotationsAs();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isActive = _isOpen;

    return Tooltip(
      message: 'File',
      waitDuration: const Duration(milliseconds: 600),
      child: InkWell(
        onTap: () => _openMenu(context),
        borderRadius: BorderRadius.circular(6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
          constraints: const BoxConstraints(minHeight: 32),
          decoration: BoxDecoration(
            color: isActive ? palette.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.folder_outlined,
                size: 15,
                color: isActive ? palette.accentBright : palette.textSecondary,
              ),
              const SizedBox(width: 5),
              Text(
                'File',
                style: TextStyle(
                  color: isActive
                      ? palette.accentBright
                      : palette.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 3),
              AnimatedRotation(
                turns: isActive ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 150),
                child: Icon(
                  Icons.expand_more,
                  size: 14,
                  color: isActive ? palette.accentBright : palette.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Menu item helpers ────────────────────────────────────────────────────────

enum _FileAction {
  openVideo,
  openYouTube,
  openAnnotation,
  browseProjects,
  saveAnnotations,
  saveAnnotationsAs,
}

PopupMenuEntry<_FileAction> _menuHeader(String title, AppPalette palette) {
  return PopupMenuItem<_FileAction>(
    enabled: false,
    height: 28,
    padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
    child: Text(
      title.toUpperCase(),
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
        color: palette.textMuted,
      ),
    ),
  );
}

PopupMenuEntry<_FileAction> _menuDivider() {
  return const PopupMenuDivider(height: 1);
}

PopupMenuEntry<_FileAction> _menuItem({
  required _FileAction action,
  required IconData icon,
  required String label,
  required AppPalette palette,
  String? shortcut,
  bool enabled = true,
}) {
  final labelColor = enabled ? palette.textPrimary : palette.textDisabled;
  final iconColor = enabled ? palette.textSecondary : palette.textDisabled;

  return PopupMenuItem<_FileAction>(
    value: action,
    enabled: enabled,
    height: 36,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: Row(
      children: [
        Icon(icon, size: 16, color: iconColor),
        const SizedBox(width: 10),
        Expanded(
          child: Text(label, style: TextStyle(fontSize: 13, color: labelColor)),
        ),
        if (shortcut != null)
          Text(
            shortcut,
            style: TextStyle(
              fontSize: 11,
              color: palette.textMuted,
              fontFamily: 'monospace',
            ),
          ),
      ],
    ),
  );
}

// ─── Shared toolbar helpers ───────────────────────────────────────────────────

class _Sep extends StatelessWidget {
  const _Sep();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      width: 1,
      height: 24,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: palette.border,
    );
  }
}

class _WorkspaceModeSwitcher extends StatelessWidget {
  final bool compact;
  final bool focusMode;
  final bool isBreakdownVisible;
  final bool isCropModeActive;
  final VoidCallback onToggleFocus;
  final VoidCallback? onToggleBreakdown;
  final VoidCallback? onToggleCropExport;

  const _WorkspaceModeSwitcher({
    required this.compact,
    required this.focusMode,
    required this.isBreakdownVisible,
    required this.isCropModeActive,
    required this.onToggleFocus,
    required this.onToggleBreakdown,
    required this.onToggleCropExport,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      height: 36,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.panelElevated,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _WorkspaceModeButton(
            icon: Icons.center_focus_strong,
            label: 'Focus',
            selected: focusMode,
            compact: compact,
            onPressed: onToggleFocus,
          ),
          if (onToggleBreakdown != null)
            _WorkspaceModeButton(
              icon: Icons.photo_library_outlined,
              label: 'Breakdown',
              tooltip: 'Animation Breakdown',
              selected: isBreakdownVisible,
              compact: compact,
              onPressed: onToggleBreakdown!,
            ),
          if (onToggleCropExport != null)
            _WorkspaceModeButton(
              icon: Icons.crop,
              label: 'Crop & Export',
              selected: isCropModeActive,
              compact: compact,
              onPressed: onToggleCropExport!,
            ),
        ],
      ),
    );
  }
}

class _WorkspaceModeButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? tooltip;
  final bool selected;
  final bool compact;
  final VoidCallback onPressed;

  const _WorkspaceModeButton({
    required this.icon,
    required this.label,
    this.tooltip,
    required this.selected,
    required this.compact,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final foreground = selected
        ? Theme.of(context).colorScheme.onPrimary
        : palette.textSecondary;
    return Tooltip(
      message: tooltip ?? label,
      waitDuration: const Duration(milliseconds: 400),
      child: Semantics(
        button: true,
        selected: selected,
        label: tooltip ?? label,
        child: Material(
          color: selected ? palette.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(7),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 10),
              child: SizedBox(
                height: 28,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16, color: foreground),
                    if (!compact) ...[
                      const SizedBox(width: 6),
                      Text(
                        label,
                        style: TextStyle(
                          color: foreground,
                          fontSize: 11,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EditableSourceLabel extends StatefulWidget {
  final String label;
  final ValueChanged<String> onRename;

  const _EditableSourceLabel({required this.label, required this.onRename});

  @override
  State<_EditableSourceLabel> createState() => _EditableSourceLabelState();
}

class _EditableSourceLabelState extends State<_EditableSourceLabel> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.label);
    _focusNode = FocusNode();
    _focusNode.addListener(_handleFocusChanged);
  }

  @override
  void didUpdateWidget(covariant _EditableSourceLabel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isEditing && oldWidget.label != widget.label) {
      _controller.text = widget.label;
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    if (_isEditing) {
      return SizedBox(
        height: 28,
        child: TextField(
          controller: _controller,
          focusNode: _focusNode,
          style: TextStyle(color: palette.textPrimary, fontSize: 11),
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 6,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
          ),
          onSubmitted: _submit,
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onDoubleTap: _startEditing,
      child: Tooltip(
        message: 'Double-click to rename video',
        child: Text(
          widget.label,
          style: TextStyle(color: palette.textMuted, fontSize: 11),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  void _startEditing() {
    setState(() {
      _isEditing = true;
      _controller.text = widget.label;
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    });
    _focusNode.requestFocus();
  }

  void _submit(String value) {
    final trimmed = value.trim();
    setState(() => _isEditing = false);
    if (trimmed.isNotEmpty && trimmed != widget.label) {
      widget.onRename(trimmed);
    } else {
      _controller.text = widget.label;
    }
  }

  void _cancelEditing() {
    if (!_isEditing) return;
    setState(() {
      _isEditing = false;
      _controller.text = widget.label;
    });
  }

  void _handleFocusChanged() {
    if (!_focusNode.hasFocus) {
      _cancelEditing();
    }
  }
}

PopupMenuItem<VoidCallback> _setting(
  IconData icon,
  String title,
  VoidCallback? action,
) => PopupMenuItem<VoidCallback>(
  value: action,
  enabled: action != null,
  height: 40,
  child: Row(
    children: [
      Icon(icon, size: 17),
      const SizedBox(width: 12),
      Flexible(child: Text(title, style: const TextStyle(fontSize: 13))),
    ],
  ),
);

class _Btn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool showBadge;

  const _Btn({
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.showBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final foregroundColor = (onPressed != null
        ? palette.textSecondary
        : palette.textDisabled);

    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: IconButton(
        icon: Badge(
          isLabelVisible: showBadge,
          backgroundColor: palette.warning,
          child: Icon(icon, size: 18, color: foregroundColor),
        ),
        onPressed: onPressed,
        iconSize: 18,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
      ),
    );
  }
}
