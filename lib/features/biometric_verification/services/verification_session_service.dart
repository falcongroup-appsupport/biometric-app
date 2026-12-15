import 'continuous_verification_service.dart';
import 'package:camera/camera.dart';

import '../../anti_spoofing/services/anti_spoofing_service.dart';

import '../../face_recognition/services/central_recognition_service.dart';

import '../enums/verification_stage.dart';
import '../config/verification_config.dart';

import '../models/verification_capture.dart';

import '../models/biometric_verification_result.dart';

import 'verification_camera_service.dart';

import 'biometric_verification_service.dart';

import 'face_continuity_service.dart';

class VerificationSessionService {

  final VerificationCameraService _cameraService =
  VerificationCameraService();

  final AntiSpoofingService _antiSpoofingService =
  AntiSpoofingService();

  final CentralRecognitionService _recognitionService =
  CentralRecognitionService();

  final BiometricVerificationService _verificationService =
  BiometricVerificationService();

  final FaceContinuityService _continuityService =
  FaceContinuityService();

  final _continuous = ContinuousVerificationService();

  Future<void> prepareAttendance(CameraController controller) => _continuous.prepare(controller);
  Future<void> releaseAttendance() => _continuous.release();

  bool _initialized = false;

  bool _running = false;
  bool _cancelRequested = false;

  bool _disposed = false;

  bool get isRunning => _running;

  // ==========================================
  // INITIALIZE
  // ==========================================

  Future<void> initialize() async {

    if (_disposed) {

      throw StateError(
        'Session service disposed',
      );
    }

    if (_initialized) return;

    await _antiSpoofingService.initialize();


    await _continuityService.initialize();

    _initialized = true;
  }

  // ==========================================
  // START VERIFICATION
  // ==========================================

  Future<BiometricVerificationResult> startVerification({

    required CameraController controller,

    required Future<bool> Function(

        CameraController controller,

        List<double> referenceEmbedding,

        ) performActiveLiveness,

    required void Function(

        VerificationStage stage,

        ) onStageChanged,

    bool attendanceMode = false,

  }) async {

    if (!_initialized ||
        _disposed ||
        _running) {

      throw StateError(
        'Verification service unavailable',
      );
    }

    _running = true;
    _cancelRequested = false;

    VerificationCapture? initialCapture;

    VerificationCapture? finalCapture;

    List<double>? initialEmbedding;

    List<double>? finalEmbedding;

    try {

      if (attendanceMode) {
        return await _continuous.verify(
          controller: controller,
          antiSpoofing: _antiSpoofingService,
          continuity: _continuityService,
          cancelled: () => _cancelRequested,
          onStageChanged: onStageChanged,
        );
      }
      await _continuous.release();
      await _recognitionService.initialize();
      final result = await _verificationService.verify(

        attendanceMode: attendanceMode,

        // ==========================================
        // STEP 1: INITIAL FACE CAPTURE
        // ==========================================

        detectFace: () async {

          initialCapture =
          await _captureWithRetry(controller, attendanceMode);

          return true;
        },

        // ==========================================
        // STEP 2: INITIAL PASSIVE LIVENESS
        // ==========================================

        checkPassiveLiveness: () async {

          final capture = initialCapture!;

          return await _antiSpoofingService.checkLiveness(

            imagePath: capture.imagePath,

            boundingBox: capture.boundingBox,
          );
        },

        // ==========================================
        // STEP 3: ACTIVE LIVENESS
        // ==========================================

        performActiveLiveness: () async {

          initialEmbedding =
          await _continuityService.generateEmbedding(

            initialCapture!,
          );

          return await performActiveLiveness(

            controller,

            List<double>.unmodifiable(
              initialEmbedding!,
            ),
          );
        },

        // ==========================================
        // STEP 4: FINAL PASSIVE LIVENESS
        // ==========================================

        checkFinalPassiveLiveness: () async {

          finalCapture =
          await _captureWithRetry(controller, attendanceMode);

          final capture = finalCapture!;

          return await _antiSpoofingService.checkLiveness(

            imagePath: capture.imagePath,

            boundingBox: capture.boundingBox,
          );
        },

        // ==========================================
        // STEP 5: FACE CONTINUITY
        // ==========================================

        validateFaceContinuity: () async {

          initialEmbedding ??= await _continuityService.generateEmbedding(initialCapture!);

          finalEmbedding =
          await _continuityService.generateEmbedding(

            finalCapture!,
          );

          return _continuityService.calculateSimilarity(

            initialEmbedding!,

            finalEmbedding!,
          );
        },

        // ==========================================
        // STEP 6: STANDARD RECOGNITION
        // ==========================================
        // This callback runs only when
        // attendanceMode is false.
        // ==========================================

        recognizeEmployee: () async {

          final embedding = finalEmbedding;

          if (embedding == null) {

            throw StateError(
              'Final embedding unavailable',
            );
          }

          return await _recognitionService.recognizeEmbedding(

            embedding,
          );
        },

        onStageChanged: onStageChanged,
      );

      // ==========================================
      // STEP 7: CHECK VERIFICATION RESULT
      // ==========================================

      if (!result.isVerified) {

        return result;
      }

      // ==========================================
      // STEP 8: VALIDATE EMBEDDING
      // ==========================================

      final embedding = finalEmbedding;

      if (embedding == null ||
          embedding.length != 128) {

        throw StateError(
          'Unable to process face verification.',
        );
      }

      if (embedding.any(

            (value) =>
        !value.isFinite ||
            value.abs() > 1.000001,

      )) {

        throw StateError(
          'Invalid face embedding.',
        );
      }

      final squaredNorm = embedding.fold<double>(

        0.0,

            (sum, value) => sum + value * value,
      );

      if ((squaredNorm - 1.0).abs() > 0.002) {

        throw StateError(
          'Face verification failed.',
        );
      }

      // ==========================================
      // STEP 9: RETURN VERIFIED EMBEDDING
      // ==========================================

      return BiometricVerificationResult(

        isVerified: result.isVerified,

        attendanceMode: result.attendanceMode,

        passiveLivenessPassed:
        result.passiveLivenessPassed,

        activeLivenessPassed:
        result.activeLivenessPassed,

        finalPassiveLivenessPassed:
        result.finalPassiveLivenessPassed,

        faceContinuityPassed:
        result.faceContinuityPassed,

        initialLiveScore:
        result.initialLiveScore,

        finalLiveScore:
        result.finalLiveScore,

        faceContinuitySimilarity:
        result.faceContinuitySimilarity,

        recognitionResult:
        result.recognitionResult,

        stage: result.stage,

        message: result.message,

        processingTimeMs:
        result.processingTimeMs,

        completedAt:
        result.completedAt,

        verifiedEmbedding:
        List<double>.unmodifiable(
          embedding,
        ),
      );

    } finally {

      // ==========================================
      // STEP 10: CLEANUP
      // ==========================================

      initialEmbedding = null;

      finalEmbedding = null;

      try {

        await _cameraService.clearCaptures();

      } finally {

        _running = false;
      }
    }
  }

  // ==========================================
  // CANCEL
  // ==========================================

  Future<VerificationCapture> _captureWithRetry(
    CameraController controller, bool attendanceMode,
  ) async {
    final attempts = attendanceMode ? VerificationConfig.attendanceCaptureAttempts : 1;
    for (var attempt = 0; attempt < attempts; attempt++) {
      if (_cancelRequested) throw StateError('Verification cancelled');
      try {
        return await _cameraService.captureFace(
          controller: controller, attendanceMode: attendanceMode,
        );
      } on FaceCaptureQualityException {
        if (attempt == attempts - 1 || _cancelRequested) rethrow;
        await Future<void>.delayed(VerificationConfig.captureRetryDelay);
      }
    }
    throw StateError('Face capture unavailable');
  }

  void cancel() {
    _cancelRequested = true;

    _verificationService.cancel();
  }

  // ==========================================
  // DISPOSE
  // ==========================================

  Future<void> dispose() async {

    if (_disposed) return;

    if (_running) {

      throw StateError(
        'Wait for verification to finish',
      );
    }

    _disposed = true;

    cancel();

    try {

      try { await _continuous.dispose(); } finally { await _cameraService.dispose(); }

    } finally {

      try {

        _antiSpoofingService.dispose();

      } finally {

        try {

          await _recognitionService.dispose();

        } finally {

          _continuityService.dispose();

          _initialized = false;
        }
      }
    }
  }
}