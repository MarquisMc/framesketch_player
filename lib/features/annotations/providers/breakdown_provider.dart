import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/frame_marker.dart';
import '../../player/providers/player_provider.dart';
import 'annotation_provider.dart';

final capturePoseRequest = StateProvider.autoDispose<int>((ref) => 0);
final _source = Provider.autoDispose(
  (ref) =>
      ref.watch(annotationProvider.select((s) => s.annotationData?.videoId)),
);
final selectedPoseId = StateProvider.autoDispose<String?>((ref) {
  ref.watch(_source);
  return null;
});
final selectedRangeId = StateProvider.autoDispose<String?>((ref) {
  ref.watch(_source);
  return null;
});
final onionEnabled = StateProvider.autoDispose<bool>((ref) => false);
final onionOpacity = StateProvider.autoDispose<double>((ref) => 0.32);
final targetRate = StateProvider.autoDispose<double?>((ref) => null);
final studyRate = Provider.autoDispose<double>(
  (ref) =>
      ref.watch(targetRate) ??
      ref.watch(
        playerProvider.select((s) => s.sourceFps ?? s.metadata?.fps ?? 30.0),
      ),
);

int studyFrame(int ms, double rate) => (ms * rate / 1000).round();

final studyRanges = Provider.autoDispose(
  (ref) => ref
      .watch(annotationMarkersProvider)
      .where((m) => m.endTimeMs != null && m.endTimeMs! > m.timeMs)
      .toList(),
);
final studyRange = Provider.autoDispose((ref) {
  final id = ref.watch(selectedRangeId);
  return ref.watch(studyRanges).where((m) => m.id == id).firstOrNull;
});

List<FrameMarker> posesInRange(List<FrameMarker> markers, FrameMarker? range) =>
    markers
        .where(
          (m) =>
              m.referencePose != null &&
              (range == null ||
                  (m.timeMs >= range.timeMs && m.timeMs <= range.endTimeMs!)),
        )
        .toList()
      ..sort((a, b) => a.timeMs.compareTo(b.timeMs));

final studyPoses = Provider.autoDispose(
  (ref) =>
      posesInRange(ref.watch(annotationMarkersProvider), ref.watch(studyRange)),
);
final inspectedPose = Provider.autoDispose((ref) {
  final id = ref.watch(selectedPoseId);
  final poses = ref.watch(studyPoses);
  return poses.where((m) => m.id == id).firstOrNull ?? poses.firstOrNull;
});

(FrameMarker?, FrameMarker?) neighbors(
  List<FrameMarker> poses,
  int ms,
  double fps,
) {
  FrameMarker? before;
  final current = studyFrame(ms, fps);
  for (final pose in poses) {
    final frame = studyFrame(pose.timeMs, fps);
    if (frame < current) before = pose;
    if (frame > current) return (before, pose);
  }
  return (before, null);
}
