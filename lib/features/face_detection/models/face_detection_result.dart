class FaceDetectionResult {
  final bool isValid;
  final int faceCount;
  final String message;

  const FaceDetectionResult({
    required this.isValid,
    required this.faceCount,
    required this.message,
  });
}