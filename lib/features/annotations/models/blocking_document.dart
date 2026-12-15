import 'stroke.dart';

/// Ordered back to front. Strokes use normalized coordinates in the reference frame.
class BlockingLayer {
  const BlockingLayer(
    this.name, {
    this.visible = true,
    this.locked = false,
    this.opacity = 1,
    this.strokes = const [],
  });
  final String name;
  final bool visible, locked;
  final double opacity;
  final List<Stroke> strokes;

  BlockingLayer copyWith({
    String? name,
    bool? visible,
    bool? locked,
    double? opacity,
    List<Stroke>? strokes,
  }) => BlockingLayer(
    name ?? this.name,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
    opacity: opacity ?? this.opacity,
    strokes: strokes ?? this.strokes,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'visible': visible,
    'locked': locked,
    'opacity': opacity,
    'strokes': strokes.map((s) => s.toJson()).toList(),
  };
  factory BlockingLayer.fromJson(Map<String, dynamic> json) => BlockingLayer(
    json['name'] as String,
    visible: json['visible'] as bool,
    locked: json['locked'] as bool,
    opacity: (json['opacity'] as num).toDouble().clamp(0.0, 1.0),
    strokes: [
      for (final stroke in json['strokes'] as List) Stroke.fromJson(stroke),
    ],
  );
}

class BlockingDocument {
  static const initial = [
    BlockingLayer('Gesture'),
    BlockingLayer('Structure'),
    BlockingLayer('Details'),
  ];
  const BlockingDocument(this.layers, this.preview);
  final List<BlockingLayer> layers;
  final String preview;
  Map<String, dynamic> toJson() => {
    'layers': [for (final l in layers) l.toJson()],
    'preview': preview,
  };
  factory BlockingDocument.fromJson(Map<String, dynamic> json) {
    final layers = [
      for (final l in json['layers'] as List) BlockingLayer.fromJson(l),
    ];
    return BlockingDocument(
      layers.isEmpty ? initial : layers,
      json['preview'] as String,
    );
  }
}
