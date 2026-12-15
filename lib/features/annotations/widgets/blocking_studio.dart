import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/utils/timecode_formatter.dart';
import '../../settings/providers/auto_save_provider.dart';
import '../models/blocking_document.dart';
import '../models/frame_marker.dart';
import '../models/stroke.dart';
import '../providers/annotation_provider.dart';
import 'blocking_painter.dart';

enum _View {
  overlay('Overlay'),
  drawing('Drawing'),
  reference('Reference'),
  pair('Side by side'),
  wipe('Wipe'),
  flip('Flip');

  const _View(this.label);
  final String label;
}

class BlockingStudio extends ConsumerStatefulWidget {
  const BlockingStudio({
    super.key,
    required this.marker,
    required this.image,
    required this.onChanged,
  });
  final FrameMarker marker;
  final ui.Image image;
  final ValueChanged<BlockingDocument> onChanged;
  @override
  ConsumerState<BlockingStudio> createState() => _StudioState();
}

typedef _Snapshot = ({List<BlockingLayer> layers, int active});

class _StudioState extends ConsumerState<BlockingStudio> {
  late List<BlockingLayer> layers =
      widget.marker.referencePose!.drawing?.layers ?? BlockingDocument.initial;
  int active = 0;
  final undo = <_Snapshot>[], redo = <_Snapshot>[];
  final colors = const [
    Color(0xffffb657),
    Color(0xff66ebff),
    Colors.white,
    Color(0xffff6685),
    Color(0xff93ef9d),
    Color(0xff14161b),
  ];
  final tools = const {
    DrawingTool.pen: (Icons.edit_outlined, 'Pencil'),
    DrawingTool.line: (Icons.show_chart, 'Line'),
    DrawingTool.circle: (Icons.circle_outlined, 'Ellipse'),
    DrawingTool.rectangle: (Icons.crop_square, 'Box'),
    DrawingTool.eraser: (Icons.auto_fix_normal, 'Eraser'),
  };
  var mode = _View.overlay;
  DrawingTool tool = DrawingTool.pen;
  int swatch = 0;
  double width = 4, opacity = .45, wipe = .5;
  Stroke? draft;
  int? pointer;
  Timer? timer, flip;
  bool showPhoto = false, dirty = false, busy = false, failed = false;
  int revision = 0;
  Size get source =>
      Size(widget.image.width.toDouble(), widget.image.height.toDouble());
  BlockingLayer get layer => layers[active];
  _Snapshot get snapshot => (layers: layers, active: active);
  bool get editable => layer.visible && !layer.locked && layer.opacity > 0;
  bool get hasArt => layers.any(
    (l) =>
        l.visible &&
        l.opacity > 0 &&
        l.strokes.any((s) => s.tool != DrawingTool.eraser),
  );

  @override
  void dispose() {
    timer?.cancel();
    flip?.cancel();
    super.dispose();
  }

  void change(List<BlockingLayer> next, [int? index]) {
    undo.add(snapshot);
    if (undo.length > 100) undo.removeAt(0);
    redo.clear();
    apply((layers: next, active: index ?? active));
  }

  void replace(int i, BlockingLayer next) => change([...layers]..[i] = next);
  void history(bool back) {
    final from = back ? undo : redo;
    if (from.isEmpty || busy || pointer != null) return;
    (back ? redo : undo).add(snapshot);
    apply(from.removeLast());
  }

  void apply(_Snapshot next) {
    setState(() {
      layers = next.layers;
      active = next.active;
      dirty = true;
      failed = false;
      revision++;
    });
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 200), publish);
  }

  Future<bool> publish() async {
    timer?.cancel();
    if (!dirty) return true;
    final token = ++revision;
    try {
      final bytes = await BlockingPainter(
        layers,
      ).png(source, edge: 480, paper: true);
      if (!mounted || revision != token) return false;
      widget.onChanged(BlockingDocument(layers, base64Encode(bytes)));
      setState(() {
        dirty = false;
        failed = false;
      });
      return true;
    } catch (_) {
      if (mounted && token == revision) setState(() => failed = true);
      return false;
    }
  }

  Future<void> done() async {
    if (busy) return;
    setState(() => busy = true);
    if (await publish() && mounted) {
      Navigator.of(context).pop();
    } else if (mounted) {
      setState(() => busy = false);
      message('Could not update the drawing. Try Done again.');
    }
  }

  void message(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> export(String type) async {
    setState(() => busy = true);
    try {
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Export blocking PNG',
        fileName: 'Blocking-${widget.marker.timeMs}ms-$type.png',
        type: FileType.custom,
        allowedExtensions: ['png'],
      );
      if (!mounted || path == null) return;
      final bytes = await BlockingPainter(layers).png(
        source,
        reference: type == 'reference' ? widget.image : null,
        paper: type == 'paper',
      );
      await File(
        path.toLowerCase().endsWith('.png') ? path : '$path.png',
      ).writeAsBytes(bytes);
      if (mounted) message('Blocking PNG exported');
    } catch (_) {
      if (mounted) message('Could not export PNG. Try a different folder.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void view(_View v) {
    flip?.cancel();
    setState(() {
      mode = v;
      showPhoto = false;
    });
    if (v == _View.flip) {
      flip = Timer.periodic(
        const Duration(milliseconds: 750),
        (_) => setState(() => showPhoto = !showPhoto),
      );
    }
  }

  StrokePoint point(Offset p, Size size) => StrokePoint(
    x: (p.dx / size.width).clamp(0.0, 1.0),
    y: (p.dy / size.height).clamp(0.0, 1.0),
  );
  void start(PointerDownEvent e, Size size) {
    if (pointer != null || e.buttons != 1) return;
    if (!editable) {
      message('Select a visible, unlocked layer to draw.');
      return;
    }
    pointer = e.pointer;
    setState(
      () => draft = Stroke(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        tool: tool,
        color: colors[swatch],
        strokeWidth: tool == DrawingTool.eraser ? width * 4 : width,
        points: [point(e.localPosition, size)],
      ),
    );
  }

  void move(PointerEvent e, Size size) {
    if (pointer != e.pointer) return;
    final points = draft!.points;
    final p = point(e.localPosition, size);
    if (p == points.last) return;
    final free =
        draft!.tool == DrawingTool.pen || draft!.tool == DrawingTool.eraser;
    setState(
      () => draft = draft!.copyWith(
        points: free ? [...points, p] : [points.first, p],
      ),
    );
  }

  void finish(PointerUpEvent e, Size size) {
    if (pointer != e.pointer) return;
    move(e, size);
    final stroke = draft!;
    pointer = null;
    draft = null;
    replace(active, layer.copyWith(strokes: [...layer.strokes, stroke]));
  }

  Widget canvas({
    required bool photo,
    required bool drawing,
    bool draw = false,
  }) {
    return Center(
      child: AspectRatio(
        aspectRatio: source.aspectRatio,
        child: LayoutBuilder(
          builder: (context, c) {
            final size = c.biggest;
            final art = CustomPaint(
              painter: BlockingPainter(layers, draft: draft, active: active),
            );
            return MouseRegion(
              cursor: draw
                  ? SystemMouseCursors.precise
                  : SystemMouseCursors.basic,
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: draw ? (e) => start(e, size) : null,
                onPointerMove: (e) => move(e, size),
                onPointerUp: (e) => finish(e, size),
                onPointerCancel: (e) {
                  if (e.pointer == pointer) {
                    setState(() {
                      pointer = null;
                      draft = null;
                    });
                  }
                },
                child: ColoredBox(
                  color: studioPaper,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (photo)
                        Opacity(
                          opacity: mode == _View.overlay ? opacity : 1,
                          child: RawImage(
                            image: widget.image,
                            fit: BoxFit.fill,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                      if (drawing && mode != _View.wipe) art,
                      if (mode == _View.wipe) ...[
                        ClipRect(
                          clipper: _Reveal(wipe),
                          child: ColoredBox(color: studioPaper, child: art),
                        ),
                        Positioned(
                          left: size.width * wipe - 1,
                          top: 0,
                          bottom: 0,
                          width: 2,
                          child: const ColoredBox(color: Colors.white),
                        ),
                        Positioned(
                          left: (size.width * wipe - 16).clamp(
                            0.0,
                            (size.width - 32).clamp(0.0, double.infinity),
                          ),
                          top: 0,
                          bottom: 0,
                          width: 32,
                          child: MouseRegion(
                            cursor: SystemMouseCursors.resizeColumn,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onHorizontalDragUpdate: (e) => setState(
                                () => wipe = (wipe + e.delta.dx / size.width)
                                    .clamp(0.0, 1.0),
                              ),
                              child: const Center(
                                child: CircleAvatar(
                                  radius: 15,
                                  child: Icon(Icons.swap_horiz, size: 17),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget stage() => switch (mode) {
    _View.pair => Row(
      children: [
        Expanded(child: canvas(photo: true, drawing: false)),
        const SizedBox(width: 8),
        Expanded(child: canvas(photo: false, drawing: true, draw: true)),
      ],
    ),
    _View.flip => canvas(photo: showPhoto, drawing: !showPhoto),
    _ => canvas(
      photo: mode != _View.drawing,
      drawing: mode != _View.reference,
      draw: mode == _View.overlay || mode == _View.drawing,
    ),
  };

  Future<void> layerAction(String action) async {
    final copy = [...layers];
    switch (action) {
      case 'Rename':
        var name = layer.name;
        final result = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Rename layer'),
            content: TextFormField(
              initialValue: name,
              autofocus: true,
              maxLength: 36,
              onChanged: (v) => name = v,
              onFieldSubmitted: (v) => Navigator.pop(ctx, v),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, name),
                child: const Text('Rename'),
              ),
            ],
          ),
        );
        if (mounted && result != null && result.trim().isNotEmpty) {
          replace(active, layer.copyWith(name: result.trim()));
        }
      case 'Duplicate':
        change(
          copy..insert(
            active + 1,
            layer.copyWith(name: '${layer.name} copy', locked: false),
          ),
          active + 1,
        );
      case 'Move up':
        change(copy..insert(active + 1, copy.removeAt(active)), active + 1);
      case 'Move down':
        change(copy..insert(active - 1, copy.removeAt(active)), active - 1);
      case 'Clear':
        replace(active, layer.copyWith(strokes: []));
      case 'Delete':
        change(copy..removeAt(active), active == 0 ? 0 : active - 1);
    }
  }

  Widget slider(
    String label,
    double value,
    ValueChanged<double> update, {
    double max = 1,
    double min = 0,
  }) => Column(
    children: [
      Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            max == 1 ? '${(value * 100).round()}%' : value.toStringAsFixed(1),
          ),
        ],
      ),
      SizedBox(
        height: 33,
        child: Slider(min: min, max: max, value: value, onChanged: update),
      ),
    ],
  );
  Widget inspector(AppPalette palette) => Material(
    color: palette.panel,
    child: ListView(
      padding: const EdgeInsets.all(14),
      children: [
        slider('Reference opacity', opacity, (v) {
          if (mode != _View.overlay) view(_View.overlay);
          setState(() => opacity = v);
        }),
        const Divider(),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Layers',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: 'Add layer',
              icon: const Icon(Icons.add),
              onPressed: () => change([
                ...layers,
                BlockingLayer('Layer ${layers.length + 1}'),
              ], layers.length),
            ),
            PopupMenuButton<String>(
              tooltip: 'Layer options',
              onSelected: layerAction,
              itemBuilder: (_) => [
                for (final action in [
                  'Rename',
                  'Duplicate',
                  if (active < layers.length - 1) 'Move up',
                  if (active > 0) 'Move down',
                  if (!layer.locked) 'Clear',
                  if (!layer.locked && layers.length > 1) 'Delete',
                ])
                  PopupMenuItem(value: action, child: Text(action)),
              ],
            ),
          ],
        ),
        for (int i = layers.length - 1; i >= 0; i--)
          Material(
            color: i == active ? palette.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              onTap: () => setState(() => active = i),
              child: Row(
                children: [
                  IconButton(
                    tooltip: layers[i].visible
                        ? 'Hide ${layers[i].name}'
                        : 'Show ${layers[i].name}',
                    icon: Icon(
                      layers[i].visible
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                    ),
                    onPressed: () => replace(
                      i,
                      layers[i].copyWith(visible: !layers[i].visible),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      layers[i].name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: i == active
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                  if (layers[i].strokes.isNotEmpty)
                    Icon(
                      Icons.draw_outlined,
                      size: 14,
                      color: palette.textSecondary,
                    ),
                  IconButton(
                    tooltip: layers[i].locked ? 'Unlock layer' : 'Lock layer',
                    icon: Icon(
                      layers[i].locked ? Icons.lock : Icons.lock_open,
                      size: 16,
                    ),
                    onPressed: () => replace(
                      i,
                      layers[i].copyWith(locked: !layers[i].locked),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        slider(
          'Layer opacity',
          layer.opacity,
          (v) => replace(active, layer.copyWith(opacity: v)),
        ),
        const Divider(),
        const SizedBox(height: 8),
        Text(
          tools[tool]!.$2,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 7,
          runSpacing: 6,
          children: [
            for (int i = 0; i < colors.length; i++)
              InkWell(
                onTap: () => setState(() {
                  swatch = i;
                  if (tool == DrawingTool.eraser) tool = DrawingTool.pen;
                }),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors[i],
                    border: Border.all(
                      color: swatch == i ? palette.textPrimary : palette.border,
                      width: swatch == i ? 2 : 1,
                    ),
                  ),
                  child: swatch == i
                      ? Icon(
                          Icons.check,
                          size: 16,
                          color: i == 5 ? Colors.white : Colors.black,
                        )
                      : null,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        slider(
          'Stroke width',
          width,
          (v) => setState(() => width = v),
          min: 1,
          max: 16,
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final pending = ref.watch(
      annotationProvider.select((s) => s.hasUnsavedChanges),
    );
    final auto = ref.watch(autoSaveProvider);
    final status = failed
        ? 'Preview failed'
        : dirty
        ? 'Updating...'
        : pending
        ? (auto ? 'Save pending' : 'Unsaved')
        : 'Saved';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) done();
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () =>
              history(true),
          const SingleActivator(
            LogicalKeyboardKey.keyZ,
            control: true,
            shift: true,
          ): () =>
              history(false),
          const SingleActivator(LogicalKeyboardKey.keyY, control: true): () =>
              history(false),
          const SingleActivator(LogicalKeyboardKey.enter, control: true): done,
          const SingleActivator(LogicalKeyboardKey.escape): done,
          const SingleActivator(LogicalKeyboardKey.keyB): () =>
              setState(() => tool = DrawingTool.pen),
          const SingleActivator(LogicalKeyboardKey.keyE): () =>
              setState(() => tool = DrawingTool.eraser),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: palette.background,
            body: SafeArea(
              child: AbsorbPointer(
                absorbing: busy,
                child: Column(
                  children: [
                    Material(
                      color: palette.panel,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.draw_outlined, color: palette.accent),
                            const SizedBox(width: 10),
                            const Text(
                              'Blocking Studio',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(width: 20),
                            Expanded(
                              child: Text(
                                '${widget.marker.label}   /   ${TimecodeFormatter.format(Duration(milliseconds: widget.marker.timeMs))}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (MediaQuery.sizeOf(context).width > 820)
                              Text(
                                status,
                                style: TextStyle(
                                  color: failed
                                      ? palette.error
                                      : palette.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            IconButton(
                              tooltip: 'Undo (Ctrl+Z)',
                              onPressed: undo.isEmpty
                                  ? null
                                  : () => history(true),
                              icon: const Icon(Icons.undo),
                            ),
                            IconButton(
                              tooltip: 'Redo (Ctrl+Y)',
                              onPressed: redo.isEmpty
                                  ? null
                                  : () => history(false),
                              icon: const Icon(Icons.redo),
                            ),
                            PopupMenuButton<String>(
                              enabled: hasArt,
                              tooltip: 'Export visible layers',
                              onSelected: export,
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'transparent',
                                  child: Text('Transparent PNG'),
                                ),
                                PopupMenuItem(
                                  value: 'paper',
                                  child: Text('PNG with dark background'),
                                ),
                                PopupMenuItem(
                                  value: 'reference',
                                  child: Text('PNG over reference'),
                                ),
                              ],
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Text(
                                  'Export PNG',
                                  style: TextStyle(
                                    color: hasArt
                                        ? palette.textPrimary
                                        : palette.textMuted,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: done,
                              child: const Text('Done'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: Row(
                        children: [
                          Material(
                            color: palette.panel,
                            child: SizedBox(
                              width: 84,
                              child: ListView(
                                padding: const EdgeInsets.all(6),
                                children: [
                                  for (final entry in tools.entries)
                                    Material(
                                      color: entry.key == tool
                                          ? palette.accentSoft
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                      child: InkWell(
                                        onTap: () => setState(() {
                                          tool = entry.key;
                                          if (mode != _View.drawing &&
                                              mode != _View.pair) {
                                            view(_View.overlay);
                                          }
                                        }),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                          child: Column(
                                            children: [
                                              Icon(
                                                entry.value.$1,
                                                size: 21,
                                                color: tool == entry.key
                                                    ? palette.accentBright
                                                    : null,
                                              ),
                                              Text(
                                                entry.value.$2,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: stage(),
                                  ),
                                ),
                                Text(
                                  switch (mode) {
                                    _View.wipe => 'Drag the divider to compare',
                                    _View.flip =>
                                      'Alternating reference and drawing',
                                    _View.reference => 'Reference only',
                                    _View.pair =>
                                      'Reference on the left   /   Draw on the right',
                                    _ =>
                                      editable
                                          ? 'Drawing on ${layer.name}'
                                          : 'Layer hidden or locked',
                                  },
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: [
                                        for (final v in _View.values)
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 3,
                                            ),
                                            child: ChoiceChip(
                                              showCheckmark: false,
                                              label: Text(v.label),
                                              selected: mode == v,
                                              onSelected: (_) => view(v),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(width: 246, child: inspector(palette)),
                        ],
                      ),
                    ),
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

class _Reveal extends CustomClipper<Rect> {
  const _Reveal(this.fraction);
  final double fraction;
  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(size.width * fraction, 0, size.width, size.height);
  @override
  bool shouldReclip(_Reveal old) => fraction != old.fraction;
}
