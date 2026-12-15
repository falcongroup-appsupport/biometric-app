
class RecognitionConfig {
  RecognitionConfig._();

  static const int embeddingSize = 128;

  static const double recognitionThreshold = 0.75;

  static const double minimumRecognitionMargin = 0.08;

  static const double duplicateFaceThreshold = 0.80;

  static const double enrollmentConsistencyThreshold = 0.65;

  static const int requiredConsecutiveMatches = 3;

  static const int minimumFaceSize = 70;
}
