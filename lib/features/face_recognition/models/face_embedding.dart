
class FaceEmbedding {
  final String employeeCode;

  final String pose;

  final List<double> embedding;

  final String modelVersion;

  final DateTime createdAt;

  FaceEmbedding({
    required this.employeeCode,
    required this.pose,
    required List<double> embedding,
    required this.modelVersion,
    required this.createdAt,
  }) : embedding = List.unmodifiable(embedding);

  Map<String, dynamic> toJson() {
    return {
      'employeeCode': employeeCode,
      'pose': pose,
      'embedding': embedding,
      'modelVersion': modelVersion,
      'createdAt': createdAt
          .toUtc()
          .toIso8601String(),
    };
  }

  factory FaceEmbedding.fromJson(
      Map<String, dynamic> json,
      ) {
    return FaceEmbedding(
      employeeCode:
      json['employeeCode'] as String,

      pose: json['pose'] as String,

      embedding: (json['embedding'] as List)
          .map(
            (value) => (value as num).toDouble(),
      )
          .toList(),

      modelVersion:
      json['modelVersion'] as String,

      createdAt: DateTime.parse(
        json['createdAt'] as String,
      ),
    );
  }
}
