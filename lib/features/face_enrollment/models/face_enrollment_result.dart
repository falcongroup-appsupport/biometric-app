import 'face_capture_result.dart';
import 'face_pose.dart';

import '../../face_recognition/utils/similarity_utils.dart';

class FaceEnrollmentResult {
  final String employeeCode;

  final String modelVersion;

  final List<FaceCaptureResult> captures;

  final DateTime enrolledAt;

  FaceEnrollmentResult({
    required this.employeeCode,
    required this.modelVersion,
    required List<FaceCaptureResult> captures,
    required this.enrolledAt,
  }) : captures = List.unmodifiable(captures);

  int get totalTemplates => captures.length;

  int get totalFeatures {
    return captures.fold<int>(
      0,
          (total, capture) =>
      total + capture.embeddingDimensions,
    );
  }

  int get totalProcessingTimeMs {
    return captures.fold<int>(
      0,
          (total, capture) =>
      total + capture.processingTimeMs,
    );
  }

  bool get isCompleted {
    return captures.length == FacePose.values.length &&
        captures.map((capture) => capture.pose).toSet()
            .containsAll(FacePose.values) &&
        captures.every(
              (capture) =>
          capture.embeddingDimensions == 128,
        );
  }

  Map<String, double> get poseSimilarities {
    final results = <String, double>{};

    for (int i = 0; i < captures.length; i++) {
      for (int j = i + 1; j < captures.length; j++) {
        final first = captures[i];
        final second = captures[j];

        final key =
            '${first.pose.name} - ${second.pose.name}';

        results[key] = SimilarityUtils.cosineSimilarity(
          first.embedding,
          second.embedding,
        );
      }
    }

    return results;
  }

  double get averageSimilarity {
    final values = poseSimilarities.values;

    if (values.isEmpty) return 0;

    return values.reduce((a, b) => a + b) /
        values.length;
  }

  Map<String, dynamic> toJson() {
    return {
      'employeeCode': employeeCode,
      'modelVersion': modelVersion,
      'totalTemplates': totalTemplates,
      'totalFeatures': totalFeatures,
      'totalProcessingTimeMs': totalProcessingTimeMs,
      'averageSimilarity': averageSimilarity,
      'poseSimilarities': poseSimilarities,
      'enrolledAt': enrolledAt.toUtc().toIso8601String(),
      'captures': captures.map(
            (capture) => capture.toJson(),
      ).toList(),
    };
  }
}