import 'face_pose.dart';

class FaceCaptureResult {
  final FacePose pose;

  final List<double> embedding;

  final double yawAngle;

  final double pitchAngle;

  final double rollAngle;

  final int faceWidth;

  final int faceHeight;

  final int processingTimeMs;

  final DateTime capturedAt;

  FaceCaptureResult({
    required this.pose,
    required List<double> embedding,
    required this.yawAngle,
    required this.pitchAngle,
    required this.rollAngle,
    required this.faceWidth,
    required this.faceHeight,
    required this.processingTimeMs,
    required this.capturedAt,
  }) : embedding = List.unmodifiable(embedding);

  int get embeddingDimensions => embedding.length;

  Map<String, dynamic> toJson() {
    return {
      'pose': pose.name,
      'embedding': embedding,
      'yawAngle': yawAngle,
      'pitchAngle': pitchAngle,
      'rollAngle': rollAngle,
      'faceWidth': faceWidth,
      'faceHeight': faceHeight,
      'processingTimeMs': processingTimeMs,
      'capturedAt': capturedAt.toUtc().toIso8601String(),
    };
  }
}