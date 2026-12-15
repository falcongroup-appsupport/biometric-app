
class AntiSpoofingConfig {

  AntiSpoofingConfig._();

  // Model configuration

  static const String modelPath =
      'assets/models/minifasnet_v2.tflite';

  static const int interpreterThreads = 2;

  // Input configuration

  static const int inputWidth = 80;

  static const int inputHeight = 80;

  static const int inputChannels = 3;

  static const double cropScale = 2.7;

  // Output configuration

  static const int outputClasses = 3;

  static const int liveClassIndex = 1;

  static const int minimumFaceSize = 70;

  // Provisional testing threshold

  static const double liveThreshold = 0.90;

  static const double probabilityTolerance = 0.001;
}
