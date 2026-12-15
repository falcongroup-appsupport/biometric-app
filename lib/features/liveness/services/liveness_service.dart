
import 'dart:math';

import 'package:falcon_biometrics/features/liveness/config/liveness_config.dart';
import 'package:falcon_biometrics/features/liveness/widgets/liveness_progress.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';


import '../models/liveness_challenge.dart';
import '../models/liveness_result.dart';

class LivenessService {

  final Random _random = Random.secure();

  final Stopwatch _clock = Stopwatch();

  List<LivenessChallenge> _challenges = [];

  int _currentIndex = 0;

  int _stableFrames = 0;

  int _movementStage = 0;

  int? _trackingId;

  Duration _challengeStartedAt = Duration.zero;

  Duration? _lastFrameAt;

  LivenessStatus _status =
      LivenessStatus.waiting;

  // ==========================================
  // CURRENT CHALLENGE
  // ==========================================

  LivenessChallenge? get currentChallenge {

    if (_currentIndex >= _challenges.length) {
      return null;
    }

    return _challenges[_currentIndex];
  }

  List<LivenessChallenge> get challenges =>
      List.unmodifiable(_challenges);

  // ==========================================
  // START NEW SESSION
  // ==========================================

  LivenessResult startSession() {

    final availableChallenges =
    List<LivenessChallenge>.from(
      LivenessChallenge.values,
    );

    availableChallenges.shuffle(_random);

    _challenges = availableChallenges
        .take(LivenessConfig.requiredChallenges)
        .toList();

    _currentIndex = 0;

    _trackingId = null;

    _lastFrameAt = null;

    _clock
      ..reset()
      ..start();

    _challengeStartedAt = Duration.zero;

    _resetMovement();

    _status = LivenessStatus.inProgress;

    return _buildResult(
      'Look straight at the camera',
    );
  }
  String _getChallengeInstruction(
      LivenessChallenge challenge,
      ) {
    if (_movementStage == 0) {
      return 'Look straight at the camera';
    }

    if (challenge == LivenessChallenge.blink) {
      return _movementStage == 1
          ? 'Close both eyes'
          : 'Open both eyes again';
    }

    if (_movementStage == 2) {
      return 'Return your head to the front';
    }

    return challenge == LivenessChallenge.turnLeft
        ? 'Turn slightly left (20–25 degrees) and hold'
        : 'Turn slightly right (20–25 degrees) and hold';
  }
  // ==========================================
  // PROCESS DETECTED FACES
  // ==========================================

  LivenessResult processFaces(
      List<Face> faces,
      ) {

    if (_status != LivenessStatus.inProgress) {

      return _buildResult(
        'Liveness session is not active',
      );
    }

    final elapsed = _clock.elapsed;

    if (elapsed >= LivenessConfig.sessionTimeout ||
        elapsed - _challengeStartedAt >=
            LivenessConfig.challengeTimeout) {

      return expireSession();
    }

    // Require exactly one face.

    if (faces.length != 1) {

      if (_trackingId != null || faces.length > 1) {

        return _fail(
          'Face continuity lost. Start again.',
        );
      }

      return _buildResult(
        'Position one face inside the guide',
      );
    }

    final face = faces.first;

    if (face.boundingBox.width <
        LivenessConfig.minimumFaceSize ||
        face.boundingBox.height <
            LivenessConfig.minimumFaceSize) {

      _resetMovement();

      return _buildResult(
        'Move closer to the camera',
      );
    }

    // Maintain the same tracked face.

    final trackingId = face.trackingId;

    if (trackingId == null) {

      return _fail(
        'Unable to track face. Start again.',
      );
    }

    if (_trackingId == null) {

      _trackingId = trackingId;

    } else if (_trackingId != trackingId) {

      return _fail(
        'Face tracking changed. Start again.',
      );
    }

    // Prevent rapid duplicate frame counting.

    final previousFrame = _lastFrameAt;

    if (previousFrame != null) {

      final gap = elapsed - previousFrame;

      if (gap > LivenessConfig.maximumFrameGap) {
        debugPrint(
          'Liveness frame gap: ${gap.inMilliseconds} ms. '
              'Movement stage reset.',
        );

        _resetMovement();
      }

      if (gap < LivenessConfig.minimumFrameInterval) {
        final challenge = currentChallenge;

        return _buildResult(
          challenge == null
              ? 'Look straight at the camera'
              : _getChallengeInstruction(challenge),
        );
      }
    }

    _lastFrameAt = elapsed;

    final challenge = currentChallenge;

    if (challenge == null) {
      return _completeSession();
    }

    bool passed = false;
    if (kDebugMode) {
      debugPrint(
        'LIVENESS | '
            'Challenge: ${challenge.name} | '
            'Stage: $_movementStage | '
            'Stable frames: $_stableFrames | '
            'Yaw: ${face.headEulerAngleY} | '
            'Left eye: ${face.leftEyeOpenProbability} | '
            'Right eye: ${face.rightEyeOpenProbability} | '
            'Tracking ID: ${face.trackingId}',
      );
    }
    switch (challenge) {

      case LivenessChallenge.blink:

        passed = _validateBlink(face);

        break;

      case LivenessChallenge.turnLeft:

        passed = _validateHeadTurn(
          face,
          turnLeft: true,
        );

        break;

      case LivenessChallenge.turnRight:

        passed = _validateHeadTurn(
          face,
          turnLeft: false,
        );

        break;
    }

    if (passed) {

      return _completeChallenge();
    }

    return _buildResult(
      _getChallengeInstruction(challenge),
    );
  }

  // ==========================================
  // BLINK VALIDATION
  // OPEN -> CLOSED -> OPEN
  // ==========================================

  bool _validateBlink(Face face) {

    final leftEye =
        face.leftEyeOpenProbability;

    final rightEye =
        face.rightEyeOpenProbability;

    final yaw = face.headEulerAngleY;

    if (leftEye == null ||
        rightEye == null ||
        yaw == null ||
        yaw.abs() >
            LivenessConfig.frontYawThreshold) {

      _resetMovement();

      return false;
    }

    final bothOpen =

        leftEye >=
            LivenessConfig.eyeOpenThreshold &&

            rightEye >=
                LivenessConfig.eyeOpenThreshold;

    final bothClosed =

        leftEye <=
            LivenessConfig.eyeClosedThreshold &&

            rightEye <=
                LivenessConfig.eyeClosedThreshold;

    // Stage 0: Initially open eyes.

    if (_movementStage == 0) {

      if (_holdCondition(bothOpen)) {

        _movementStage = 1;

        _stableFrames = 0;
      }

      return false;
    }

    // Stage 1: Close both eyes.

    if (_movementStage == 1) {

      if (bothClosed) {

        _movementStage = 2;

        _stableFrames = 0;
      }

      return false;
    }

    // Stage 2: Open both eyes again.

    return _holdCondition(bothOpen);
  }

  // ==========================================
  // HEAD TURN VALIDATION
  // FRONT -> SIDE -> FRONT
  // ==========================================

  bool _validateHeadTurn(

      Face face, {

        required bool turnLeft,

      }) {

    final yaw = face.headEulerAngleY;

    if (yaw == null) {

      _resetMovement();

      return false;
    }

    final isFront = yaw.abs() <=
        LivenessConfig.frontYawThreshold;

    // Direction convention follows enrollment.
    // Verify on the actual front camera.

    final isTurned = turnLeft

        ? yaw >=
        LivenessConfig.headTurnThreshold

        : yaw <=
        -LivenessConfig.headTurnThreshold;

    if (_movementStage == 0) {

      if (_holdCondition(isFront)) {

        _movementStage = 1;

        _stableFrames = 0;
      }

      return false;
    }

    if (_movementStage == 1) {

      if (_holdCondition(isTurned)) {

        _movementStage = 2;

        _stableFrames = 0;
      }

      return false;
    }

    return _holdCondition(isFront);
  }

  // ==========================================
  // STABLE FRAME VALIDATION
  // ==========================================

  bool _holdCondition(bool condition) {

    if (!condition) {

      _stableFrames = 0;

      return false;
    }

    _stableFrames++;

    return _stableFrames >=
        LivenessConfig.requiredStableFrames;
  }

  // ==========================================
  // COMPLETE CURRENT CHALLENGE
  // ==========================================

  LivenessResult _completeChallenge() {

    _currentIndex++;

    _resetMovement();

    if (_currentIndex >= _challenges.length) {

      return _completeSession();
    }

    _challengeStartedAt = _clock.elapsed;

    return _buildResult(
      'Look straight for the next challenge',
    );
  }

  LivenessResult _completeSession() {

    _status = LivenessStatus.completed;

    _clock.stop();

    return _buildResult(
      'Active liveness challenges completed',
    );
  }

  LivenessResult expireSession() {

    _status = LivenessStatus.expired;

    _clock.stop();

    return _buildResult(
      'Liveness session expired. Start again.',
    );
  }

  LivenessResult _fail(String message) {

    _status = LivenessStatus.failed;

    _clock.stop();

    return _buildResult(message);
  }

  // ==========================================
  // RESET
  // ==========================================

  void _resetMovement() {

    _movementStage = 0;

    _stableFrames = 0;
  }

  void reset() {

    _clock
      ..stop()
      ..reset();

    _challenges = [];

    _currentIndex = 0;

    _trackingId = null;

    _lastFrameAt = null;

    _resetMovement();

    _status = LivenessStatus.waiting;
  }

  // ==========================================
  // BUILD RESULT
  // ==========================================

  LivenessResult _buildResult(
      String message,
      ) {

    return LivenessResult(

      status: _status,

      currentChallenge: currentChallenge,

      completedChallenges: _currentIndex,

      totalChallenges: _challenges.length,

      message: message,
    );
  }
}
