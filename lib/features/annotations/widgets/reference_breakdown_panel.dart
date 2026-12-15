import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/frame_marker_file_service.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/utils/timecode_formatter.dart';
import '../../loop/providers/loop_provider.dart';
import '../../player/providers/player_provider.dart';
import '../models/frame_marker.dart';
import '../models/reference_pose.dart';
import '../providers/annotation_provider.dart';
import '../services/reference_pose_image.dart';
import '../services/reference_study_sheet.dart';

class ReferenceBreakdownPanel extends ConsumerStatefulWidget {
  const ReferenceBreakdownPanel({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  ConsumerState<ReferenceBreakdownPanel> createState() =>
      _ReferenceBreakdownPanelState();
}

class _ReferenceBreakdownPanelState
    extends ConsumerState<ReferenceBreakdownPanel> {
  bool _editing = false;
  bool _exporting = false;

  Future<void> _editPose([FrameMarker? marker]) async {
    if (_editing) return;
    final video = ref.read(playerProvider);
    final player = video.player;
    final data = ref.read(annotationProvider).annotationData;
    if (player == null || data == null) return;
    final playerNotifier = ref.read(playerProvider.notifier);
    final annotations = ref.read(annotationProvider.notifier);
    bool sourceIsCurrent() =>
        identical(ref.read(playerProvider).player, player) &&
        ref.read(annotationProvider).annotationData?.videoId == data.videoId;

    setState(() => _editing = true);
    try {
      var position = Duration(milliseconds: marker?.timeMs ?? 0);
      var still = marker?.referencePose?.referencePng;
      if (still == null) {
        await playerNotifier.pause();
        if (!mounted || !sourceIsCurrent()) return;
        position = ref.read(playerProvider).position;
        final screenshot = await player.screenshot();
        if (screenshot == null) {
          throw const FormatException('No frame available.');
        }
        still = await encodeReferencePoseStill(screenshot);
        if (!mounted || !sourceIsCurrent()) return;
        if (ref.read(playerProvider).position != position) {
          _message(
            'The playhead moved during capture. Try again while paused.',
          );
          return;
        }
      }

      if (!mounted || !sourceIsCurrent()) return;
      final draft = await showDialog<_PoseDraft>(
        context: context,
        builder: (context) => _PoseDialog(
          marker: marker,
          timecode: TimecodeFormatter.format(position),
          still: still!,
        ),
      );
      if (!mounted || !sourceIsCurrent() || draft == null) return;
      annotations.upsertMarker(
        markerId: marker?.id,
        timeMs: position.inMilliseconds,
        endTimeMs: marker?.endTimeMs,
        label: draft.label,
        note: draft.note,
        color: marker?.color ?? AppPalette.of(context).annotationSwatches.first,
        referencePose: draft.pose,
      );
    } catch (_) {
      if (mounted) _message('Could not capture the frame. Try another frame.');
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  Future<void> _exportSheet() async {
    if (_exporting) return;
    final data = ref.read(annotationProvider).annotationData;
    if (data == null) return;
    final source = ref.read(playerProvider);
    final baseName = FrameMarkerFileService().buildSuggestedBaseName(data);
    setState(() => _exporting = true);
    try {
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Export Study Sheet',
        fileName: '${baseName}_study_sheet.html',
        type: FileType.custom,
        allowedExtensions: ['html'],
      );
      if (path == null) return;
      final output = path.toLowerCase().endsWith('.html') ? path : '$path.html';
      await File(output).writeAsString(
        buildReferenceStudySheet(
          sourceTitle: source.currentDisplayLabel ?? baseName,
          youtubeUrl: data.youtubeUrl,
          markers: data.markers,
        ),
      );
      if (mounted) _message('Study sheet saved.');
    } catch (_) {
      if (mounted) _message('Could not save the study sheet.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _jumpToPose(FrameMarker marker) async {
    final player = ref.read(playerProvider).player;
    try {
      await ref.read(playerProvider.notifier).pause();
      if (!mounted || !identical(ref.read(playerProvider).player, player)) {
        return;
      }
      final loop = ref.read(loopProvider);
      if (loop.isSectionLoopActive && marker.timeMs >= loop.loopEndMs!) {
        ref.read(loopProvider.notifier).toggleSectionLoop();
      }
      await ref.read(annotationProvider.notifier).seekToMarker(marker);
    } catch (_) {
      if (mounted) _message('Could not jump to the saved pose.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final canCapture =
        ref.watch(playerProvider.select((state) => state.player != null)) &&
        ref.watch(
          annotationProvider.select((state) => state.annotationData != null),
        );
    final markers = ref
        .watch(annotationMarkersProvider)
        .where((marker) => marker.referencePose != null)
        .toList();

    return Material(
      color: palette.panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 12, right: 4, top: 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Animation Breakdown',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Close breakdown',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: widget.onClose,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: canCapture && !_editing
                        ? () => _editPose()
                        : null,
                    icon: const Icon(Icons.add_a_photo_outlined, size: 17),
                    label: const Text('Capture pose'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'Export study sheet',
                  onPressed: markers.isEmpty || _exporting
                      ? null
                      : _exportSheet,
                  icon: const Icon(Icons.file_download_outlined, size: 20),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: palette.border),
          Expanded(
            child: markers.isEmpty
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'Pause on a key pose and capture it to start your study.',
                      style: TextStyle(color: palette.textSecondary),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: markers.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final marker = markers[index];
                      return _PoseCard(
                        key: ValueKey(marker.id),
                        marker: marker,
                        onEdit: _editing ? null : () => _editPose(marker),
                        onJump: () => _jumpToPose(marker),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _PoseCard extends StatelessWidget {
  const _PoseCard({
    super.key,
    required this.marker,
    required this.onEdit,
    required this.onJump,
  });

  final FrameMarker marker;
  final VoidCallback? onEdit;
  final VoidCallback onJump;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final pose = marker.referencePose!;
    final timecode = TimecodeFormatter.format(
      Duration(milliseconds: marker.timeMs),
    );
    return Material(
      color: palette.panelElevated,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Tooltip(
            message: 'Go to $timecode',
            child: Semantics(
              button: true,
              label: 'Go to ${marker.label} at $timecode',
              child: InkWell(
                onTap: onJump,
                child: _PoseStills(pose: pose),
              ),
            ),
          ),
          ListTile(
            dense: true,
            onTap: onJump,
            title: Text(
              marker.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              marker.label == pose.kind.label
                  ? timecode
                  : '${pose.kind.label} · $timecode',
            ),
            trailing: IconButton(
              tooltip: 'Edit pose',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 18),
            ),
          ),
          if (marker.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                marker.note,
                style: TextStyle(color: palette.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}

class _PoseStills extends StatelessWidget {
  const _PoseStills({required this.pose});

  final ReferencePose pose;

  @override
  Widget build(BuildContext context) {
    final blocking = pose.blockingPng;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _StillImage(png: pose.referencePng, label: 'Reference'),
        ),
        if (blocking != null)
          Expanded(
            child: _StillImage(png: blocking, label: 'Blocking'),
          ),
      ],
    );
  }
}

class _StillImage extends StatefulWidget {
  const _StillImage({required this.png, required this.label});

  final String png;
  final String label;

  @override
  State<_StillImage> createState() => _StillImageState();
}

class _StillImageState extends State<_StillImage> {
  late ImageProvider? _image = _decode();

  ImageProvider? _decode() {
    try {
      return MemoryImage(base64Decode(widget.png));
    } on FormatException {
      return null;
    }
  }

  @override
  void didUpdateWidget(covariant _StillImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.png != oldWidget.png) {
      _image = _decode();
    }
  }

  @override
  Widget build(BuildContext context) {
    const invalidImage = Center(child: Icon(Icons.broken_image_outlined));
    final image = _image;

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ColoredBox(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (image == null)
              invalidImage
            else
              Image(
                image: image,
                fit: BoxFit.contain,
                semanticLabel: '${widget.label} pose',
                errorBuilder: (context, error, stack) => invalidImage,
              ),
            Positioned(
              bottom: 5,
              left: 5,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  child: Text(
                    widget.label,
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PoseDraft {
  const _PoseDraft(this.label, this.note, this.pose);

  final String label;
  final String note;
  final ReferencePose pose;
}

class _PoseDialog extends StatefulWidget {
  const _PoseDialog({
    required this.marker,
    required this.timecode,
    required this.still,
  });

  final FrameMarker? marker;
  final String timecode;
  final String still;

  @override
  State<_PoseDialog> createState() => _PoseDialogState();
}

class _PoseDialogState extends State<_PoseDialog> {
  late final _label = TextEditingController(text: widget.marker?.label);
  late final _note = TextEditingController(text: widget.marker?.note);
  late var _kind =
      widget.marker?.referencePose?.kind ?? ReferencePoseKind.contact;
  late String? _blocking = widget.marker?.referencePose?.blockingPng;
  bool _picking = false;
  String? _imageError;

  ReferencePose get _pose => ReferencePose(
    kind: _kind,
    referencePng: widget.still,
    blockingPng: _blocking,
  );

  @override
  void dispose() {
    _label.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _attachBlocking() async {
    setState(() {
      _picking = true;
      _imageError = null;
    });
    try {
      final result = await FilePicker.platform.pickFiles(
        dialogTitle: 'Attach Blocking Still',
        type: FileType.custom,
        allowedExtensions: ['png', 'jpg', 'jpeg', 'webp'],
      );
      final path = result?.files.single.path;
      if (path == null || !mounted) return;
      final still = await encodeReferencePoseStill(
        await File(path).readAsBytes(),
      );
      if (mounted) setState(() => _blocking = still);
    } catch (_) {
      if (mounted) setState(() => _imageError = 'Could not open that image.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.marker == null ? 'Capture pose' : 'Edit pose'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: _blocking == null ? 272 : null,
                  child: _PoseStills(pose: _pose),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.timecode,
                style: const TextStyle(fontFamily: 'monospace'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<ReferencePoseKind>(
                initialValue: _kind,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Pose type'),
                items: [
                  for (final kind in ReferencePoseKind.values)
                    DropdownMenuItem(value: kind, child: Text(kind.label)),
                ],
                onChanged: (kind) => setState(() => _kind = kind!),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _label,
                decoration: InputDecoration(
                  labelText: 'Title (optional)',
                  hintText: _kind.label,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _note,
                minLines: 1,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Study notes',
                  hintText: 'What should you carry into your animation?',
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: _picking ? null : _attachBlocking,
                    icon: const Icon(Icons.image_outlined, size: 18),
                    label: Text(
                      _blocking == null
                          ? 'Attach blocking still'
                          : 'Replace blocking still',
                    ),
                  ),
                  if (_blocking != null)
                    IconButton(
                      tooltip: 'Remove blocking still',
                      onPressed: _picking
                          ? null
                          : () => setState(() => _blocking = null),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                ],
              ),
              if (_imageError != null)
                Text(
                  _imageError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _picking
              ? null
              : () {
                  final title = _label.text.trim();
                  Navigator.of(context).pop(
                    _PoseDraft(
                      title.isEmpty ? _kind.label : title,
                      _note.text.trim(),
                      _pose,
                    ),
                  );
                },
          child: const Text('Save pose'),
        ),
      ],
    );
  }
}
