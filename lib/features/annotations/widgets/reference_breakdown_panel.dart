import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import '../models/blocking_document.dart';
import 'blocking_studio.dart';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/frame_marker_file_service.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/utils/timecode_formatter.dart';
import '../../loop/providers/loop_provider.dart';
import '../../player/providers/player_provider.dart';
import '../models/frame_marker.dart';
import '../providers/breakdown_provider.dart';
import 'pose_onion.dart';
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

  Future<void> _capture() async {
    if (_editing) return;
    final video = ref.read(playerProvider);
    final player = video.player;
    final id = ref.read(annotationProvider).annotationData?.videoId;
    if (player == null || id == null) return;
    bool current() =>
        mounted &&
        identical(ref.read(playerProvider).player, player) &&
        ref.read(annotationProvider).annotationData?.videoId == id;
    setState(() => _editing = true);
    try {
      await ref.read(playerProvider.notifier).pause();
      if (!mounted || !current()) return;
      final pos = ref.read(playerProvider).position;
      final ms = pos.inMilliseconds;
      final existing = ref
          .read(annotationMarkersProvider)
          .where((m) => m.referencePose != null && m.timeMs == ms)
          .firstOrNull;
      if (existing == null) {
        final image = await player.screenshot();
        if (image == null) throw const FormatException();
        final still = await encodeReferencePoseStill(image);
        if (!mounted || !current()) return;
        if (ref.read(playerProvider).position != pos) {
          _message('Playhead moved. Pause and capture again.');
          return;
        }
        ref
            .read(annotationProvider.notifier)
            .upsertMarker(
              timeMs: ms,
              label:
                  'Pose ${ref.read(annotationMarkersProvider).where((m) => m.referencePose != null).length + 1}',
              color: AppPalette.of(context).annotationSwatches.first,
              referencePose: ReferencePose(
                kind: ReferencePoseKind.other,
                referencePng: still,
              ),
            );
      }
      final range = ref.read(studyRange);
      if (range != null && (ms < range.timeMs || ms > range.endTimeMs!)) {
        ref.read(selectedRangeId.notifier).state = null;
        _message('Outside the range. Showing all poses.');
      }
      final pose = ref.read(studyPoses).firstWhere((m) => m.timeMs == ms);
      ref.read(selectedPoseId.notifier).state = pose.id;
      if (existing != null) _message('This pose is already saved.');
    } catch (_) {
      if (mounted) {
        _message('Could not capture the frame. Try again while paused.');
      }
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  Future<void> _exportSheet() async {
    if (_exporting) return;
    final data = ref.read(annotationProvider).annotationData;
    if (data == null) return;
    final poses = ref.read(studyPoses);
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
          markers: poses,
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

  @override
  Widget build(BuildContext context) {
    final pose = ref.watch(inspectedPose);
    final ready =
        ref.watch(
          playerProvider.select((s) => s.player != null && !s.isLoading),
        ) &&
        ref.watch(annotationProvider.select((s) => s.annotationData != null));
    ref.listen(capturePoseRequest, (_, _) {
      if (ready) _capture();
    });
    final enabled = ref.watch(onionEnabled);
    final palette = AppPalette.of(context);
    return Material(
      color: palette.panel,
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Pose inspector',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: 'Export visible poses as study sheet',
                onPressed: pose == null || _exporting ? null : _exportSheet,
                icon: const Icon(Icons.download_outlined, size: 19),
              ),
              IconButton(
                tooltip: 'Close breakdown',
                onPressed: widget.onClose,
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: ready && !_editing ? _capture : null,
                icon: const Icon(Icons.add_a_photo_outlined, size: 17),
                label: Text(
                  _editing ? 'Capturing...' : 'Capture pose    Shift+P',
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Row(
                  children: [
                    const Expanded(child: Text('Onion skin')),
                    Switch(
                      value: enabled,
                      onChanged: (v) =>
                          ref.read(onionEnabled.notifier).state = v,
                    ),
                  ],
                ),
                if (enabled) ...[
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Previous',
                        style: TextStyle(color: Colors.lightBlueAccent),
                      ),
                      Text(
                        'Next',
                        style: TextStyle(color: Colors.orangeAccent),
                      ),
                    ],
                  ),
                  Slider(
                    value: ref.watch(onionOpacity),
                    min: 0.05,
                    max: 0.8,
                    onChanged: (v) => ref.read(onionOpacity.notifier).state = v,
                  ),
                  const Text(
                    'Pause to see neighboring poses.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
                const Divider(),
                if (pose == null)
                  const Text(
                    'Find a key moment and capture it. Select a thumbnail below to revisit a pose.',
                  )
                else
                  _Inspector(key: ValueKey(pose.id), marker: pose),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PoseFilmstrip extends ConsumerStatefulWidget {
  const PoseFilmstrip({super.key});
  @override
  ConsumerState<PoseFilmstrip> createState() => _FilmstripState();
}

class _FilmstripState extends ConsumerState<PoseFilmstrip> {
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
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
      ref.read(selectedPoseId.notifier).state = marker.id;
      await ref.read(annotationProvider.notifier).seekToMarker(marker);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not jump to the saved pose.')),
        );
      }
    }
  }

  void _range(List<FrameMarker> poses) {
    final notifier = ref.read(annotationProvider.notifier);
    final start = poses.first.timeMs;
    final end = poses.last.timeMs;
    final existing = ref
        .read(studyRanges)
        .where((m) => m.timeMs == start && m.endTimeMs == end)
        .firstOrNull;
    if (existing == null) {
      notifier.upsertMarker(
        label: 'Study ${ref.read(studyRanges).length + 1}',
        timeMs: start,
        preserveTime: true,
        endTimeMs: end,
        color: Colors.teal,
      );
    }
    final range =
        existing ??
        ref
            .read(studyRanges)
            .where((m) => m.timeMs == start && m.endTimeMs == end)
            .lastOrNull;
    ref.read(selectedRangeId.notifier).state = range?.id;
  }

  @override
  Widget build(BuildContext context) {
    final poses = ref.watch(studyPoses);
    final selected = ref.watch(inspectedPose);
    final range = ref.watch(studyRange);
    final ranges = ref.watch(studyRanges);
    final rate = ref.watch(studyRate);
    final palette = AppPalette.of(context);
    ref.listen(inspectedPose.select((p) => p?.id), (_, id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !scroll.hasClients) return;
        final index = ref.read(studyPoses).indexWhere((p) => p.id == id);
        if (index < 0) return;
        final x = index * 164.0;
        final width = scroll.position.viewportDimension;
        if (x < scroll.offset || x + 112 > scroll.offset + width) {
          scroll.animateTo(
            (x - width / 2 + 56).clamp(0.0, scroll.position.maxScrollExtent),
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
          );
        }
      });
    });
    return Material(
      color: palette.panel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(height: 1),
          SizedBox(
            height: 36,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  Text(
                    '${poses.length} poses',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 18),
                  DropdownButtonHideUnderline(
                    child: DropdownButton<double>(
                      value: ref.watch(targetRate) ?? 0,
                      items: [
                        DropdownMenuItem(
                          value: 0.0,
                          child: Text(
                            'Source ${ref.watch(playerProvider.select((s) => s.sourceFps ?? 30.0)).toStringAsFixed(2)} fps',
                          ),
                        ),
                        for (final fps in [12, 24, 30, 60])
                          DropdownMenuItem(
                            value: fps.toDouble(),
                            child: Text('$fps fps'),
                          ),
                      ],
                      onChanged: (v) => ref.read(targetRate.notifier).state =
                          v == 0 ? null : v,
                    ),
                  ),
                  const VerticalDivider(width: 24),
                  SizedBox(
                    width: 145,
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: range?.id ?? '',
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('All poses'),
                          ),
                          for (final m in ranges)
                            DropdownMenuItem(
                              value: m.id,
                              child: Text(
                                m.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) =>
                            ref.read(selectedRangeId.notifier).state = v,
                      ),
                    ),
                  ),
                  if (range == null)
                    TextButton.icon(
                      onPressed:
                          poses.length >= 2 &&
                              poses.last.timeMs > poses.first.timeMs
                          ? () => _range(poses)
                          : null,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Range from poses'),
                    )
                  else
                    TextButton.icon(
                      onPressed: () async {
                        try {
                          await ref
                              .read(annotationProvider.notifier)
                              .replayMarkerRange(range);
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Could not replay range.'),
                              ),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.replay, size: 16),
                      label: const Text('Replay range'),
                    ),
                ],
              ),
            ),
          ),
          if (poses.isNotEmpty)
            SizedBox(
              height: 91,
              child: Scrollbar(
                controller: scroll,
                child: ListView.builder(
                  controller: scroll,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 7),
                  itemCount: poses.length,
                  itemBuilder: (context, i) {
                    final m = poses[i];
                    final frame = studyFrame(m.timeMs, rate);
                    final active = m.id == selected?.id;
                    return Row(
                      children: [
                        Tooltip(
                          message:
                              '${m.label}  /  ${TimecodeFormatter.format(Duration(milliseconds: m.timeMs))}',
                          child: InkWell(
                            onTap: () => _jumpToPose(m),
                            child: Container(
                              width: 112,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                  color: active
                                      ? Theme.of(context).colorScheme.primary
                                      : palette.border,
                                  width: 2,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Expanded(
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        PoseImage(
                                          png: m.referencePose!.referencePng,
                                        ),
                                        Align(
                                          alignment: Alignment.bottomLeft,
                                          child: ColoredBox(
                                            color: Colors.black87,
                                            child: Text(
                                              ' F$frame ',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    m.label,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (i + 1 < poses.length)
                          SizedBox(
                            width: 52,
                            child: Tooltip(
                              message: '${poses[i + 1].timeMs - m.timeMs} ms',
                              child: Center(
                                child: Text(
                                  '+${studyFrame(poses[i + 1].timeMs, rate) - frame}f',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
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
    final blocking = pose.displayBlocking;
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

class _Inspector extends ConsumerStatefulWidget {
  const _Inspector({super.key, required this.marker});
  final FrameMarker marker;
  @override
  ConsumerState<_Inspector> createState() => _InspectorState();
}

class _InspectorState extends ConsumerState<_Inspector> {
  late final _label = TextEditingController(text: widget.marker.label);
  late final _note = TextEditingController(text: widget.marker.note);
  late var _kind = widget.marker.referencePose!.kind;
  late String? _blocking = widget.marker.referencePose!.blockingPng;
  late BlockingDocument? _drawing = widget.marker.referencePose!.drawing;
  Future<void> _openStudio() async {
    setState(() {
      _picking = true;
      _imageError = null;
    });
    ui.Image? image;
    try {
      await ref.read(playerProvider.notifier).pause();
      if (!mounted) return;
      final codec = await ui.instantiateImageCodec(
        base64Decode(_pose.referencePng),
      );
      try {
        image = (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
      if (!mounted) return;
      final route = MaterialPageRoute<void>(
        builder: (_) => BlockingStudio(
          marker: widget.marker,
          image: image!,
          onChanged: (drawing) {
            if (!mounted) throw StateError('The pose is no longer open.');
            setState(() => _drawing = drawing);
            _save();
          },
        ),
      );
      await Navigator.of(context).push(route);
      await route.completed;
    } catch (_) {
      if (mounted) {
        setState(() => _imageError = 'Could not open the captured frame.');
      }
    } finally {
      image?.dispose();
      if (mounted) setState(() => _picking = false);
    }
  }

  void _save() {
    final m = widget.marker;
    ref
        .read(annotationProvider.notifier)
        .upsertMarker(
          markerId: m.id,
          timeMs: m.timeMs,
          endTimeMs: m.endTimeMs,
          label: _label.text.trim().isEmpty ? _kind.label : _label.text,
          note: _note.text,
          color: m.color,
          referencePose: _pose,
        );
  }

  bool _picking = false;
  String? _imageError;

  ReferencePose get _pose => ReferencePose(
    kind: _kind,
    referencePng: widget.marker.referencePose!.referencePng,
    blockingPng: _blocking,
    drawing: _drawing,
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
      if (mounted) {
        setState(() => _blocking = still);
        _save();
      }
    } catch (_) {
      if (mounted) setState(() => _imageError = 'Could not open that image.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.tonalIcon(
          onPressed: _picking ? null : _openStudio,
          icon: const Icon(Icons.draw_outlined, size: 18),
          label: Text(_drawing == null ? 'Create blocking' : 'Edit blocking'),
        ),
        const SizedBox(height: 8),
        _PoseStills(pose: _pose),
        Row(
          children: [
            Expanded(
              child: Text(
                'F${studyFrame(widget.marker.timeMs, ref.watch(studyRate))}   ${TimecodeFormatter.format(Duration(milliseconds: widget.marker.timeMs))}',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
            IconButton(
              tooltip: 'Remove pose',
              icon: const Icon(Icons.delete_outline, size: 18),
              onPressed: () {
                final marker = widget.marker;
                final container = ProviderScope.containerOf(
                  context,
                  listen: false,
                );
                final source = container
                    .read(annotationProvider)
                    .annotationData
                    ?.videoId;
                ref.read(annotationProvider.notifier).deleteMarker(marker.id);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text('Pose removed'),
                    action: SnackBarAction(
                      label: 'Undo',
                      onPressed: () {
                        if (container
                                .read(annotationProvider)
                                .annotationData
                                ?.videoId ==
                            source) {
                          container
                              .read(annotationProvider.notifier)
                              .mergeMarkers([marker]);
                        }
                      },
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        DropdownButtonFormField<ReferencePoseKind>(
          initialValue: _kind,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Pose type'),
          items: [
            for (final kind in ReferencePoseKind.values)
              DropdownMenuItem(value: kind, child: Text(kind.label)),
          ],
          onChanged: (kind) {
            if (kind == null) return;
            if (_label.text == _kind.label ||
                RegExp(r'^Pose [0-9]+$').hasMatch(_label.text)) {
              _label.text = kind.label;
            }
            setState(() => _kind = kind);
            _save();
          },
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _label,
          onChanged: (_) => _save(),
          onTapOutside: (_) => FocusScope.of(context).unfocus(),
          decoration: InputDecoration(
            labelText: 'Title (optional)',
            hintText: _kind.label,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _note,
          onChanged: (_) => _save(),
          onTapOutside: (_) => FocusScope.of(context).unfocus(),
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
                    ? 'Import blocking still'
                    : 'Replace imported still',
              ),
            ),
            if (_blocking != null)
              IconButton(
                tooltip: 'Remove imported still',
                onPressed: _picking
                    ? null
                    : () {
                        setState(() => _blocking = null);
                        _save();
                      },
                icon: const Icon(Icons.close, size: 18),
              ),
          ],
        ),
        if (_drawing != null && _blocking != null)
          _StillImage(png: _blocking!, label: 'Imported still'),
        if (_imageError != null)
          Text(
            _imageError!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }
}
