import 'dart:ui';

class VerificationCapture {
  final String imagePath;

  final Rect boundingBox;

  final DateTime capturedAt;

  const VerificationCapture({
    required this.imagePath,
    required this.boundingBox,
    required this.capturedAt,
  });
}