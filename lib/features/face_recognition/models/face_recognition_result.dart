
import 'employee_match_score.dart';

class FaceRecognitionResult {
  final bool isRecognized;

  final String? employeeCode;

  final double similarity;

  final String message;

  final double? secondBestSimilarity;

  final String? matchedPose;

  final int processingTimeMs;

  final int comparedTemplates;

  final int registeredEmployees;

  final List<EmployeeMatchScore> scores;

  FaceRecognitionResult({
    required this.isRecognized,
    this.employeeCode,
    required this.similarity,
    required this.message,
    this.secondBestSimilarity,
    this.matchedPose,
    this.processingTimeMs = 0,
    this.comparedTemplates = 0,
    this.registeredEmployees = 0,
    List<EmployeeMatchScore> scores = const [],
  }) : scores = List.unmodifiable(scores);

  double? get similarityMargin {
    if (secondBestSimilarity == null) {
      return null;
    }

    return similarity - secondBestSimilarity!;
  }

  FaceRecognitionResult withProcessingTime(
      int milliseconds,
      ) {
    return FaceRecognitionResult(
      isRecognized: isRecognized,
      employeeCode: employeeCode,
      similarity: similarity,
      message: message,
      secondBestSimilarity: secondBestSimilarity,
      matchedPose: matchedPose,
      processingTimeMs: milliseconds,
      comparedTemplates: comparedTemplates,
      registeredEmployees: registeredEmployees,
      scores: scores,
    );
  }
}
