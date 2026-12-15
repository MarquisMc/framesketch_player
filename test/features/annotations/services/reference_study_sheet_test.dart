import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framesketch_player/features/annotations/models/frame_marker.dart';
import 'package:framesketch_player/features/annotations/models/reference_pose.dart';
import 'package:framesketch_player/features/annotations/services/reference_study_sheet.dart';

void main() {
  test('study sheet shows poses in order and escapes imported text', () {
    const pose = ReferencePose(
      kind: ReferencePoseKind.contact,
      referencePng: 'c291cmNl',
      blockingPng: 'YmxvY2tpbmc=',
    );
    final sheet = buildReferenceStudySheet(
      sourceTitle: 'Gallop <reference>',
      youtubeUrl: 'https://www.youtube.com/watch?v=hnMyezk7kAw',
      markers: const [
        FrameMarker(
          id: 'second',
          timeMs: 2100,
          label: 'Second contact',
          note: '<script>test</script>',
          color: Colors.red,
          referencePose: pose,
        ),
        FrameMarker(
          id: 'marker',
          timeMs: 800,
          label: 'Plain marker',
          color: Colors.red,
        ),
        FrameMarker(
          id: 'first',
          timeMs: 100,
          label: 'First contact',
          color: Colors.red,
          referencePose: pose,
        ),
      ],
    );

    expect(
      sheet.indexOf('First contact'),
      lessThan(sheet.indexOf('Second contact')),
    );
    expect(sheet, contains('00:00:02.100'));
    expect(sheet, contains('Gallop &lt;reference&gt;'));
    expect(sheet, contains('&lt;script&gt;test&lt;&#47;script&gt;'));
    expect(sheet, contains('data:image/png;base64,c291cmNl'));
    expect(sheet, contains('data:image/png;base64,YmxvY2tpbmc='));
    expect(sheet, isNot(contains('Plain marker')));
    expect(sheet, isNot(contains('<script>')));
  });
}
