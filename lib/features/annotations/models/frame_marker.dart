// ignore_for_file: invalid_annotation_target

import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import 'reference_pose.dart';

part 'frame_marker.freezed.dart';
part 'frame_marker.g.dart';

@freezed
class FrameMarker with _$FrameMarker {
  @JsonSerializable(explicitToJson: true)
  const factory FrameMarker({
    required String id,
    required int timeMs,
    @JsonKey(includeIfNull: false) int? endTimeMs,
    @JsonKey(includeIfNull: false) ReferencePose? referencePose,
    required String label,
    @Default('') String note,
    @JsonKey(fromJson: _colorFromJson, toJson: _colorToJson)
    required Color color,
  }) = _FrameMarker;

  factory FrameMarker.fromJson(Map<String, dynamic> json) =>
      _$FrameMarkerFromJson(json);
}

Color _colorFromJson(int value) => Color(value);
int _colorToJson(Color color) => color.toARGB32();
