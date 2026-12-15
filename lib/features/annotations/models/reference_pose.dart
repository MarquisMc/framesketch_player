import 'blocking_document.dart';

enum ReferencePoseKind {
  contact('Contact'),
  compression('Compression'),
  passing('Passing pose'),
  weightShift('Weight shift'),
  anticipation('Anticipation'),
  extension('Extension'),
  suspension('Suspension'),
  silhouette('Silhouette change'),
  other('Other');

  const ReferencePoseKind(this.label);

  final String label;
}

class ReferencePose {
  const ReferencePose({
    required this.kind,
    required this.referencePng,
    this.blockingPng,
    this.drawing,
  });

  final ReferencePoseKind kind;
  final String referencePng;
  final String? blockingPng;
  final BlockingDocument? drawing;
  String? get displayBlocking => drawing?.preview ?? blockingPng;

  factory ReferencePose.fromJson(Map<String, dynamic> json) => ReferencePose(
    kind: ReferencePoseKind.values.firstWhere(
      (kind) => kind.name == json['kind'],
      orElse: () => ReferencePoseKind.other,
    ),
    referencePng: json['referencePng'] as String,
    blockingPng: json['blockingPng'] as String?,
    drawing: json['drawing'] == null
        ? null
        : BlockingDocument.fromJson(json['drawing']),
  );

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'referencePng': referencePng,
    'blockingPng': ?blockingPng,
    'drawing': ?drawing?.toJson(),
  };
}
