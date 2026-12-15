
import '../config/recognition_config.dart';

import '../models/biometric_validation_result.dart';

import '../utils/similarity_utils.dart';

import '../../face_enrollment/models/face_capture_result.dart';

import 'face_template_storage.dart';

import 'face_embedding_service.dart';

class BiometricValidationService {
  final FaceTemplateStorage _storage =
  FaceTemplateStorage();

  // ==========================================
  // VALIDATE EMBEDDING
  // ==========================================

  bool isValidEmbedding(List<double> embedding) {
    return embedding.length ==
        RecognitionConfig.embeddingSize &&
        embedding.every(
              (value) => value.isFinite,
        ) &&
        embedding.any(
              (value) => value != 0,
        );
  }

  // ==========================================
  // DUPLICATE FACE CHECK
  // ==========================================

  Future<BiometricValidationResult> checkDuplicateFace({
    required List<double> embedding,
    required String employeeCode,
  }) async {
    if (!isValidEmbedding(embedding)) {
      return BiometricValidationResult.failure(
        message: 'Invalid biometric embedding',
      );
    }

    final normalizedCode =
    employeeCode.trim().toUpperCase();

    if (normalizedCode.isEmpty) {
      return BiometricValidationResult.failure(
        message: 'Registration ID is required',
      );
    }

    final templates =
    await _storage.getAllTemplates();

    double highestSimilarity = -1.0;

    String? matchedEmployee;

    for (final template in templates) {
      if (template.employeeCode.trim().toUpperCase() ==
          normalizedCode) {
        continue;
      }

      if (template.modelVersion !=
          FaceEmbeddingService.modelVersion) {
        continue;
      }

      if (!isValidEmbedding(template.embedding)) {
        continue;
      }

      final similarity =
      SimilarityUtils.cosineSimilarity(
        embedding,
        template.embedding,
      );

      if (matchedEmployee == null ||
          similarity > highestSimilarity) {
        highestSimilarity = similarity;

        matchedEmployee = template.employeeCode;
      }
    }

    if (matchedEmployee != null &&
        highestSimilarity >=
            RecognitionConfig.duplicateFaceThreshold) {
      return BiometricValidationResult.failure(
        message: 'Potential duplicate face registration',
        similarity: highestSimilarity,
        matchedEmployeeCode: matchedEmployee,
      );
    }

    return BiometricValidationResult.success(
      message: 'No potential duplicate detected',
      similarity: matchedEmployee == null
          ? null
          : highestSimilarity,
    );
  }

  // ==========================================
  // FACE POSE CONSISTENCY
  // ==========================================

  BiometricValidationResult validatePoseConsistency({
    required FaceCaptureResult currentCapture,
    required List<FaceCaptureResult> previousCaptures,
  }) {
    if (!isValidEmbedding(currentCapture.embedding)) {
      return BiometricValidationResult.failure(
        message: 'Invalid captured face embedding',
      );
    }

    if (previousCaptures.isEmpty) {
      return BiometricValidationResult.success(
        message: 'First face template accepted',
      );
    }

    double lowestSimilarity = 1.0;

    for (final previousCapture in previousCaptures) {
      if (!isValidEmbedding(
        previousCapture.embedding,
      )) {
        return BiometricValidationResult.failure(
          message: 'Invalid previous face template',
        );
      }

      final similarity =
      SimilarityUtils.cosineSimilarity(
        currentCapture.embedding,
        previousCapture.embedding,
      );

      if (similarity < lowestSimilarity) {
        lowestSimilarity = similarity;
      }

      if (similarity <
          RecognitionConfig.enrollmentConsistencyThreshold) {
        return BiometricValidationResult.failure(
          message:
          'Face is inconsistent with previous capture',
          similarity: similarity,
        );
      }
    }

    return BiometricValidationResult.success(
      message: 'Face consistency validated',
      similarity: lowestSimilarity,
    );
  }

  // ==========================================
  // COMPLETE ENROLLMENT VALIDATION
  // ==========================================

  Future<BiometricValidationResult> validateEnrollment({
    required String employeeCode,
    required List<FaceCaptureResult> captures,
  }) async {
    if (captures.length != 3 ||
        captures.map((capture) => capture.pose)
            .toSet().length != 3) {
      return BiometricValidationResult.failure(
        message: 'Three different face poses are required',
      );
    }

    final previousCaptures =
    <FaceCaptureResult>[];

    for (final capture in captures) {
      final consistencyResult =
      validatePoseConsistency(
        currentCapture: capture,
        previousCaptures: previousCaptures,
      );

      if (!consistencyResult.isValid) {
        return consistencyResult;
      }

      final duplicateResult =
      await checkDuplicateFace(
        embedding: capture.embedding,
        employeeCode: employeeCode,
      );

      if (!duplicateResult.isValid) {
        return duplicateResult;
      }

      previousCaptures.add(capture);
    }

    return BiometricValidationResult.success(
      message: 'Enrollment validation completed',
    );
  }
}
