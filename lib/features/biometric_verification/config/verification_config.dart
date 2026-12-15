class VerificationConfig {
  VerificationConfig._();

  static const int minimumFaceSize = 70;
  // Pilot settings: foreground face must clearly dominate other faces.
  static const double primaryFaceAreaRatio = 2.25;
  static const int attendanceCaptureAttempts = 5;
  static const Duration captureRetryDelay = Duration(milliseconds: 250);

  static const int embeddingSize = 128;

  static const int requiredChallenges = 2;

  static const Duration challengeTimeout =
  Duration(seconds: 10);

  static const Duration sessionTimeout =
  Duration(seconds: 45);

  static const double passiveLivenessThreshold =
  0.90;

  static const double faceContinuityThreshold =
  0.75;

  static const bool requirePassiveLiveness = true;

  static const bool requireActiveLiveness = true;

  static const bool requireFinalPassiveCheck = true;
  static const double continuousIdentityThreshold =
  0.75;

  static const Duration identityCheckInterval =
  Duration(milliseconds: 500);

  static const Duration maximumIdentityCheckGap =
  Duration(seconds: 4);

  static const int minimumIdentityChecks = 3;
}