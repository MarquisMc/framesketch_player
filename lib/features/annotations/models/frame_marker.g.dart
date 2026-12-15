// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'frame_marker.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$FrameMarkerImpl _$$FrameMarkerImplFromJson(Map<String, dynamic> json) =>
    _$FrameMarkerImpl(
      id: json['id'] as String,
      timeMs: (json['timeMs'] as num).toInt(),
      endTimeMs: (json['endTimeMs'] as num?)?.toInt(),
      referencePose: json['referencePose'] == null
          ? null
          : ReferencePose.fromJson(
              json['referencePose'] as Map<String, dynamic>,
            ),
      label: json['label'] as String,
      note: json['note'] as String? ?? '',
      color: _colorFromJson((json['color'] as num).toInt()),
    );

Map<String, dynamic> _$$FrameMarkerImplToJson(_$FrameMarkerImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'timeMs': instance.timeMs,
      if (instance.endTimeMs case final value?) 'endTimeMs': value,
      if (instance.referencePose?.toJson() case final value?)
        'referencePose': value,
      'label': instance.label,
      'note': instance.note,
      'color': _colorToJson(instance.color),
    };
