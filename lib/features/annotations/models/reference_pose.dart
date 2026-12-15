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
  });

  final ReferencePoseKind kind;
  final String referencePng;
  final String? blockingPng;

  factory ReferencePose.fromJson(Map<String, dynamic> json) => ReferencePose(
    kind: ReferencePoseKind.values.firstWhere(
      (kind) => kind.name == json['kind'],
      orElse: () => ReferencePoseKind.other,
    ),
    referencePng: json['referencePng'] as String,
    blockingPng: json['blockingPng'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'referencePng': referencePng,
    'blockingPng': ?blockingPng,
  };
}
