class LivenessConfig {
  LivenessConfig._();

  static const int requiredChallenges = 2;

  static const int minimumFaceSize = 70;

  static const double eyeOpenThreshold = 0.75;

  static const double eyeClosedThreshold = 0.25;

  static const double frontYawThreshold = 10.0;

  static const double headTurnThreshold = 20.0;

  static const int requiredStableFrames = 3;

  static const Duration challengeTimeout =
  Duration(seconds: 10);

  static const Duration sessionTimeout =
  Duration(seconds: 30);

  static const Duration minimumFrameInterval =
  Duration(milliseconds: 80);

  static const Duration maximumFrameGap =
  Duration(milliseconds: 1200);
}