import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../player/providers/player_provider.dart';
import '../providers/breakdown_provider.dart';

class PoseOnion extends ConsumerWidget {
  const PoseOnion({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(onionEnabled) ||
        ref.watch(playerProvider.select((s) => s.isPlaying))) {
      return const SizedBox.shrink();
    }
    final ms = ref.watch(
      playerProvider.select((s) => s.position.inMilliseconds),
    );
    final fps = ref.watch(
      playerProvider.select((s) => s.sourceFps ?? s.metadata?.fps ?? 30.0),
    );
    final (before, after) = neighbors(ref.watch(studyPoses), ms, fps);
    final opacity = ref.watch(onionOpacity);
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          for (final (marker, tint) in [
            (before, Colors.lightBlueAccent),
            (after, Colors.orangeAccent),
          ])
            if (marker != null)
              Opacity(
                opacity: opacity,
                child: PoseImage(
                  png: marker.referencePose!.referencePng,
                  tint: tint,
                ),
              ),
        ],
      ),
    );
  }
}

class PoseImage extends StatefulWidget {
  const PoseImage({super.key, required this.png, this.tint});
  final String png;
  final Color? tint;
  @override
  State<PoseImage> createState() => _PoseImageState();
}

class _PoseImageState extends State<PoseImage> {
  late MemoryImage? image = decode();

  MemoryImage? decode() {
    try {
      return MemoryImage(base64Decode(widget.png));
    } on FormatException {
      return null;
    }
  }

  @override
  void didUpdateWidget(covariant PoseImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.png != widget.png) image = decode();
  }

  @override
  Widget build(BuildContext context) {
    final tint = widget.tint;
    final fallback = tint == null
        ? const Icon(Icons.broken_image_outlined)
        : const SizedBox.shrink();
    if (image == null) return fallback;
    final still = Image(
      image: image!,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => fallback,
    );
    if (tint == null) return still;
    // Map brightness to the guide color without painting a flat veil over shadows.
    return ColorFiltered(
      colorFilter: ColorFilter.matrix([
        for (final c in [tint.r, tint.g, tint.b]) ...[
          0.65 * c,
          0.92 * c,
          0.28 * c,
          0.0,
          0.0,
        ],
        0,
        0,
        0,
        1,
        0,
      ]),
      child: still,
    );
  }
}
