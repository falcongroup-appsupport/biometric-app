
import '../models/face_embedding.dart';
import '../models/face_recognition_result.dart';
import '../models/employee_match_score.dart';

import '../utils/similarity_utils.dart';

class FaceMatchingService {
  FaceRecognitionResult identifyEmployee({
    required List<double> capturedEmbedding,
    required List<FaceEmbedding> registeredFaces,
    required String modelVersion,
    required double threshold,
    required double minimumMargin,
  }) {
    if (threshold < -1 ||
        threshold > 1 ||
        !threshold.isFinite ||
        minimumMargin < 0 ||
        minimumMargin > 2 ||
        !minimumMargin.isFinite) {
      throw ArgumentError(
        'Invalid recognition configuration',
      );
    }

    if (!_isValidEmbedding(capturedEmbedding)) {
      throw StateError(
        'Invalid captured face embedding',
      );
    }

    final compatibleTemplates =
    registeredFaces.where(
          (template) =>
      template.modelVersion == modelVersion &&
          _isValidEmbedding(template.embedding),
    ).toList();

    if (compatibleTemplates.isEmpty) {
      return FaceRecognitionResult(
        isRecognized: false,
        similarity: 0,
        message: 'No compatible registered templates',
      );
    }

    final Map<String, List<FaceEmbedding>>
    groupedTemplates = {};

    // Group all templates by employee code.

    for (final template in compatibleTemplates) {
      groupedTemplates
          .putIfAbsent(
        template.employeeCode,
            () => [],
      )
          .add(template);
    }

    final List<EmployeeMatchScore> scores = [];

    // Compare captured face with each employee.

    for (final entry in groupedTemplates.entries) {
      double bestSimilarity = -1.0;

      String bestPose = '';

      for (final template in entry.value) {
        final similarity =
        SimilarityUtils.cosineSimilarity(
          capturedEmbedding,
          template.embedding,
        );

        if (bestPose.isEmpty ||
            similarity > bestSimilarity) {
          bestSimilarity = similarity;

          bestPose = template.pose;
        }
      }

      scores.add(
        EmployeeMatchScore(
          employeeCode: entry.key,
          similarity: bestSimilarity,
          matchedPose: bestPose,
          comparedTemplates: entry.value.length,
        ),
      );
    }

    // Highest score first.

    scores.sort(
          (first, second) =>
          second.similarity.compareTo(
            first.similarity,
          ),
    );

    final bestMatch = scores.first;

    final secondBestSimilarity =
    scores.length > 1
        ? scores[1].similarity
        : null;

    final margin = secondBestSimilarity == null
        ? null
        : bestMatch.similarity -
        secondBestSimilarity;

    final passesThreshold =
        bestMatch.similarity >= threshold;

    final passesMargin =
        margin == null || margin >= minimumMargin;

    final recognized =
        passesThreshold && passesMargin;

    String message;

    if (!passesThreshold) {
      message = 'Unknown person';
    } else if (!passesMargin) {
      message = 'Ambiguous face match';
    } else {
      message = 'Employee matched';
    }

    return FaceRecognitionResult(
      isRecognized: recognized,

      employeeCode: recognized
          ? bestMatch.employeeCode
          : null,

      similarity: bestMatch.similarity,

      secondBestSimilarity:
      secondBestSimilarity,

      matchedPose: recognized
          ? bestMatch.matchedPose
          : null,

      message: message,

      comparedTemplates:
      compatibleTemplates.length,

      registeredEmployees:
      groupedTemplates.length,

      scores: scores,
    );
  }

  bool _isValidEmbedding(
      List<double> embedding,
      ) {
    return embedding.length == 128 &&
        embedding.every(
              (value) => value.isFinite,
        ) &&
        embedding.any(
              (value) => value != 0,
        );
  }
}
