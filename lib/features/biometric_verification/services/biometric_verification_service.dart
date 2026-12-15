import 'dart:async';

import '../../anti_spoofing/models/anti_spoofing_result.dart';
import '../../face_recognition/models/central_recognition_result.dart';

import '../config/verification_config.dart';
import 'verification_camera_service.dart';
import '../enums/verification_stage.dart';
import '../models/biometric_verification_result.dart';

class BiometricVerificationService {
  bool _isProcessing = false;

  int _generation = 0;

  bool get isProcessing => _isProcessing;

  // ==========================================
  // CANCEL VERIFICATION
  // ==========================================

  void cancel() {
    _generation++;
  }

  // ==========================================
  // VERIFY LIVE FACE
  // ==========================================

  Future<BiometricVerificationResult> verify({

    required Future<bool> Function()
    detectFace,

    required Future<AntiSpoofingResult> Function()
    checkPassiveLiveness,

    required Future<bool> Function()
    performActiveLiveness,

    required Future<AntiSpoofingResult> Function()
    checkFinalPassiveLiveness,

    required Future<double> Function()
    validateFaceContinuity,

    required Future<CentralRecognitionResult> Function()
    recognizeEmployee,

    required void Function(VerificationStage)
    onStageChanged,

    bool attendanceMode = false,

  }) async {

    if (_isProcessing) {
      throw StateError(
        'Verification already running',
      );
    }

    _isProcessing = true;

    final generation = ++_generation;

    final stopwatch = Stopwatch()..start();

    bool passivePassed = false;
    bool activePassed = false;
    bool finalPassivePassed = false;
    bool continuityPassed = false;

    double? initialScore;
    double? finalScore;
    double? continuityScore;

    CentralRecognitionResult? recognition;

    // ==========================================
    // VALIDATE SESSION
    // ==========================================

    void ensureSessionValid() {

      if (generation != _generation) {
        throw StateError(
          'Verification cancelled',
        );
      }

      if (stopwatch.elapsed >=
          VerificationConfig.sessionTimeout) {

        throw TimeoutException(
          'Verification session expired',
        );
      }
    }

    // ==========================================
    // BUILD FINAL RESULT
    // ==========================================

    BiometricVerificationResult finish({

      required bool verified,

      required VerificationStage stage,

      required String message,

    }) {

      onStageChanged(stage);

      return BiometricVerificationResult(

        isVerified: verified,

        attendanceMode: attendanceMode,

        passiveLivenessPassed: passivePassed,

        activeLivenessPassed: activePassed,

        finalPassiveLivenessPassed:
        finalPassivePassed,

        faceContinuityPassed:
        continuityPassed,

        initialLiveScore: initialScore,

        finalLiveScore: finalScore,

        faceContinuitySimilarity:
        continuityScore,

        recognitionResult: recognition,

        stage: stage,

        message: message,

        processingTimeMs:
        stopwatch.elapsedMilliseconds,

        completedAt: DateTime.now().toUtc(),
      );
    }

    try {

      ensureSessionValid();

      // ==========================================
      // STEP 1: FACE DETECTION
      // ==========================================

      onStageChanged(
        VerificationStage.detectingFace,
      );

      final faceDetected = await detectFace();

      ensureSessionValid();

      if (!faceDetected) {

        return finish(

          verified: false,

          stage: VerificationStage.failed,

          message:
          'Please position one face clearly '
              'in front of the camera.',
        );
      }

      // ==========================================
      // STEP 2: INITIAL PASSIVE LIVENESS
      // ==========================================

      onStageChanged(
        VerificationStage.passiveLiveness,
      );

      final passiveResult =
      await checkPassiveLiveness();

      ensureSessionValid();

      initialScore = passiveResult.liveScore;

      passivePassed =
          passiveResult.isLive &&
              initialScore.isFinite &&
              initialScore <= 1.0 &&
              initialScore >=
                  VerificationConfig.passiveLivenessThreshold;

      if (!passivePassed) {

        return finish(

          verified: false,

          stage: VerificationStage.failed,

          message:
          'Live face verification failed. '
              'Please keep your face visible '
              'and try again.',
        );
      }

      // ==========================================
      // STEP 3: ACTIVE LIVENESS
      // ==========================================

      if (!attendanceMode) {
      onStageChanged(
        VerificationStage.activeLiveness,
      );

      activePassed =
      await performActiveLiveness();

      ensureSessionValid();

      if (!activePassed) {

        return finish(

          verified: false,

          stage: VerificationStage.failed,

          message:
          'Face movement verification failed. '
              'Please follow the camera instructions '
              'and try again.',
        );
      }

      }

      // ==========================================
      // STEP 4: FINAL PASSIVE LIVENESS
      // ==========================================

      onStageChanged(
        VerificationStage.finalPassiveLiveness,
      );

      final finalPassiveResult =
      await checkFinalPassiveLiveness();

      ensureSessionValid();

      finalScore = finalPassiveResult.liveScore;

      finalPassivePassed =
          finalPassiveResult.isLive &&
              finalScore.isFinite &&
              finalScore <= 1.0 &&
              finalScore >=
                  VerificationConfig.passiveLivenessThreshold;

      if (!finalPassivePassed) {

        return finish(

          verified: false,

          stage: VerificationStage.failed,

          message:
          'Live face verification failed. '
              'Please try again.',
        );
      }

      // ==========================================
      // STEP 5: FACE CONTINUITY
      // ==========================================

      onStageChanged(
        VerificationStage.faceContinuity,
      );

      continuityScore =
      await validateFaceContinuity();

      ensureSessionValid();

      continuityPassed =
          continuityScore.isFinite &&
              continuityScore <= 1.0 &&
              continuityScore >=
                  VerificationConfig.faceContinuityThreshold;

      if (!continuityPassed) {

        return finish(

          verified: false,

          stage: VerificationStage.failed,

          message:
          'Face identity could not be confirmed '
              'throughout verification. '
              'Please try again.',
        );
      }

      // ==========================================
      // STEP 6: ATTENDANCE MODE
      // ==========================================
      // All liveness and continuity checks passed.
      //
      // Employee identification will be performed
      // by the backend attendance API.
      // ==========================================

      if (attendanceMode) {

        ensureSessionValid();

        return finish(

          verified: true,

          stage: VerificationStage.verified,

          message: 'Live face verification completed.',
        );
      }

      // ==========================================
      // STEP 7: STANDARD RECOGNITION MODE
      // ==========================================

      onStageChanged(
        VerificationStage.recognizingEmployee,
      );

      recognition = await recognizeEmployee();

      ensureSessionValid();

      if (!recognition.recognized ||
          recognition.employeeId == null) {

        return finish(

          verified: false,

          stage: VerificationStage.failed,

          message:
          'Face not recognized. Please try again. '
              'If your face is not registered, '
              'contact the IT Team or HR Department.',
        );
      }

      // ==========================================
      // STEP 8: SUCCESS
      // ==========================================

      return finish(

        verified: true,

        stage: VerificationStage.verified,

        message:
        'Biometric verification successful.',
      );

    } catch (error) {

      final cancelled =
          generation != _generation;

      return finish(

        verified: false,

        stage: cancelled
            ? VerificationStage.cancelled
            : VerificationStage.failed,

        message: cancelled
            ? 'Verification cancelled.'
            : error is TimeoutException
            ? 'Verification expired. Please try again.'
            : error is FaceCaptureQualityException
            ? error.message
            : 'Unable to complete face verification. '
            'Please try again.',
      );

    } finally {

      stopwatch.stop();

      _isProcessing = false;
    }
  }
}