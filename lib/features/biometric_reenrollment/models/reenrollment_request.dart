import '../../face_enrollment/models/face_capture_result.dart';

class ReenrollmentRequest {
  static const String supportedModelVersion =
      'qualcomm-mobilefacenet-aligned-v2';

  static const int embeddingSize = 128;

  final String modelVersion;
  final List<FaceCaptureResult> captures;

  ReenrollmentRequest({
    this.modelVersion = supportedModelVersion,
    required List<FaceCaptureResult> captures,
  }) : captures = List.unmodifiable(captures);

  bool get isValid {
    if (modelVersion != supportedModelVersion) {
      return false;
    }

    if (captures.length != 3) {
      return false;
    }

    final poses = captures
        .map((capture) =>
        capture.pose.name.toUpperCase())
        .toSet();

    if (!poses.containsAll({
      'FRONT',
      'RIGHT',
      'LEFT',
    })) {
      return false;
    }

    for (final capture in captures) {
      if (!_isValidEmbedding(capture.embedding)) {
        return false;
      }
    }

    return true;
  }

  bool _isValidEmbedding(
      List<double> embedding,
      ) {
    if (embedding.length != embeddingSize) {
      return false;
    }

    double squaredNorm = 0.0;

    for (final value in embedding) {
      if (!value.isFinite ||
          value.abs() > 1.000001) {
        return false;
      }

      squaredNorm += value * value;
    }

    return (squaredNorm - 1.0).abs() <= 0.001;
  }

  Map<String, dynamic> toJson() {
    if (!isValid) {
      throw StateError(
        'Invalid biometric re-enrollment request',
      );
    }

    return {
      'modelVersion': modelVersion,

      'templates': captures.map((capture) {
        return {
          'pose':
          capture.pose.name.toUpperCase(),

          'embedding':
          capture.embedding,

          'capturedAt':
          capture.capturedAt
              .toUtc()
              .toIso8601String(),
        };
      }).toList(),
    };
  }
}