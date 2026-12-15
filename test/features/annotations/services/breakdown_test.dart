import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framesketch_player/features/annotations/models/frame_marker.dart';
import 'package:framesketch_player/features/annotations/models/reference_pose.dart';
import 'package:framesketch_player/features/annotations/providers/breakdown_provider.dart';

FrameMarker pose(int ms) => FrameMarker(
  id: '$ms',
  timeMs: ms,
  label: 'pose',
  color: Colors.red,
  referencePose: const ReferencePose(
    kind: ReferencePoseKind.other,
    referencePng: '',
  ),
);
void main() {
  final poses = [pose(0), pose(333), pose(680), pose(1000)];
  const range = FrameMarker(
    id: 'range',
    timeMs: 333,
    endTimeMs: 680,
    label: 'study',
    color: Colors.blue,
  );
  test('Study includes both ends and excludes plain markers', () {
    expect(
      posesInRange([range, ...poses.reversed], range),
      poses.sublist(1, 3),
    );
    expect(posesInRange([range, ...poses], null), poses);
  });
  test('Target rate changes spacing without moving timestamps', () {
    expect(studyFrame(680, 30) - studyFrame(333, 30), 10);
    expect(studyFrame(680, 24) - studyFrame(333, 24), 8);
    expect(studyFrame(1001, 29.97), 30);
  });
  test('Onion excludes the current source frame even with seek jitter', () {
    expect(neighbors(poses, 336, 30), (poses.first, poses[2]));
    expect(neighbors(poses, 500, 30), (poses[1], poses[2]));
    expect(neighbors(poses, 0, 30), (null, poses[1]));
    expect(neighbors(poses, 1000, 30), (poses[2], null));
    expect(neighbors([], 0, 30), (null, null));
  });
}
