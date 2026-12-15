class AttendanceImageConfig {
  AttendanceImageConfig._();

  static const bool enabled = true;

  // Maximum image size
  static const int maxImageSizeKB = 20;

  static const int maxImageSizeBytes =
      maxImageSizeKB * 1024;

  // Image resolution
  static const int imageWidth = 512;

  static const int imageHeight = 512;

  // JPEG quality
  static const int initialQuality = 80;

  static const int minimumQuality = 25;

  static const int qualityReductionStep = 5;

  // Resolution fallback
  static const int minimumResolution = 128;

  static const double resolutionReductionFactor = 0.85;

  // Face crop padding
  static const double facePadding = 1.30;
}