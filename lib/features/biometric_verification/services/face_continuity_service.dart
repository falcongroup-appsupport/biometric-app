import 'dart:ui';
import 'normalized_camera_frame.dart';
import 'package:image/image.dart' as img;
import 'dart:math';

import '../../face_recognition/services/face_embedding_service.dart';

import '../config/verification_config.dart';
import '../models/verification_capture.dart';

class FaceContinuityService {
  final FaceEmbeddingService _embeddingService =
  FaceEmbeddingService();

  bool _initialized = false;
  bool _disposed = false;

  Future<void> initialize() async {
    if (_disposed) {
      throw StateError(
        'Face continuity service disposed',
      );
    }

    if (_initialized) return;

    await _embeddingService.initialize();

    _initialized = true;
  }

  // ==========================================
  // GENERATE FACE EMBEDDING
  // ==========================================

  Future<List<double>> generateEmbedding(
      VerificationCapture capture,
      ) async {
    if (!_initialized || _disposed) {
      throw StateError(
        'Face continuity service unavailable',
      );
    }

    final embedding =
    await _embeddingService.generateEmbedding(
      capture.imagePath,
      boundingBox: capture.boundingBox,
    );

    _validateEmbedding(embedding);

    return embedding;
  }

  Future<List<double>> generateFromImage(img.Image image, Rect box, {NormalizedCameraFrame? normalizedFrame}) async {
    if (!_initialized || _disposed) throw StateError('Face continuity unavailable');
    final embedding = await _embeddingService.generateEmbeddingFromImage(image: image, boundingBox: box, normalizedFrame: normalizedFrame);
    _validateEmbedding(embedding);
    return embedding;
  }

  // ==========================================
  // VALIDATE EMBEDDING
  // ==========================================

  void _validateEmbedding(
      List<double> embedding,
      ) {
    if (embedding.length !=
        VerificationConfig.embeddingSize) {
      throw StateError(
        'Invalid embedding dimensions',
      );
    }

    double squaredNorm = 0;

    for (final value in embedding) {
      if (!value.isFinite ||
          value.abs() > 1.000001) {
        throw StateError(
          'Invalid embedding value',
        );
      }

      squaredNorm += value * value;
    }

    if ((squaredNorm - 1.0).abs() > 0.001) {
      throw StateError(
        'Embedding is not normalized',
      );
    }
  }

  // ==========================================
  // COSINE SIMILARITY
  // ==========================================

  double calculateSimilarity(
      List<double> first,
      List<double> second,
      ) {
    _validateEmbedding(first);
    _validateEmbedding(second);

    double dotProduct = 0;
    double firstNorm = 0;
    double secondNorm = 0;

    for (int i = 0; i < first.length; i++) {
      dotProduct += first[i] * second[i];

      firstNorm += first[i] * first[i];

      secondNorm += second[i] * second[i];
    }

    final denominator =
        sqrt(firstNorm) * sqrt(secondNorm);

    if (denominator == 0 ||
        !denominator.isFinite) {
      throw StateError(
        'Invalid embedding norm',
      );
    }

    final similarity =
        dotProduct / denominator;

    if (!similarity.isFinite) {
      throw StateError(
        'Invalid similarity score',
      );
    }

    return similarity.clamp(-1.0, 1.0).toDouble();
  }

  // ==========================================
  // VALIDATE FACE CONTINUITY
  // ==========================================

  bool isSameFace(double similarity) {
    return similarity.isFinite &&
        similarity >=
            VerificationConfig.faceContinuityThreshold &&
        similarity <= 1.0;
  }

  // ==========================================
  // DISPOSE
  // ==========================================

  void dispose() {
    if (_disposed) return;

    _disposed = true;
    _initialized = false;

    _embeddingService.dispose();
  }
}