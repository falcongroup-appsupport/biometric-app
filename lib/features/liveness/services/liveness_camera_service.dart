
import 'dart:async';

import 'package:camera/camera.dart';
import 'package:falcon_biometrics/features/biometric_verification/services/continuous_identity_service.dart';
import 'package:falcon_biometrics/features/face_recognition/services/camera_frame_embedding_service.dart';
import 'package:falcon_biometrics/features/face_recognition/services/face_embedding_service.dart';
import 'package:falcon_biometrics/features/liveness/config/liveness_config.dart';
import 'package:falcon_biometrics/features/liveness/widgets/liveness_progress.dart';
import 'package:flutter/foundation.dart';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';


import '../models/liveness_result.dart';

import 'liveness_frame_service.dart';

import 'liveness_service.dart';

class LivenessCameraService {

  final LivenessFrameService _frameService =
  LivenessFrameService();

  final LivenessService _livenessService =
  LivenessService();

  final FaceDetector _faceDetector =
  FaceDetector(

    options: FaceDetectorOptions(

      performanceMode: FaceDetectorMode.fast,

      enableClassification: true,

      enableTracking: true,

      enableLandmarks: true,

      minFaceSize: 0.10,
    ),
  );
  final ContinuousIdentityService _identityService =
  ContinuousIdentityService();

  final FaceEmbeddingService _embeddingService =
  FaceEmbeddingService();

  late final CameraFrameEmbeddingService
  _frameEmbeddingService =
  CameraFrameEmbeddingService(
    embeddingService: _embeddingService,
  );

  bool _requireIdentityValidation = false;

  int _lastCompletedChallenges = 0;
  final StreamController<LivenessResult>
  _resultController =
  StreamController<LivenessResult>.broadcast();

  final StreamController<String>
  _errorController =
  StreamController<String>.broadcast();

  final Stopwatch _frameClock = Stopwatch();

  CameraController? _cameraController;

  Future<void>? _frameTask;

  Future<void> _operation = Future.value();

  Timer? _sessionTimer;

  Duration? _lastProcessedFrame;

  bool _isRunning = false;

  bool _isProcessing = false;

  bool _isDisposed = false;

  int _generation = 0;

  // ==========================================
  // PUBLIC GETTERS
  // ==========================================

  Stream<LivenessResult> get results =>
      _resultController.stream;

  Stream<String> get errors =>
      _errorController.stream;

  bool get isRunning => _isRunning;

  bool get isProcessing => _isProcessing;

  // ==========================================
  // SERIALIZE CAMERA OPERATIONS
  // ==========================================

  Future<void> _enqueue(
      Future<void> Function() action,
      ) {

    final next = _operation.then(
          (_) => action(),
    );

    _operation = next.then<void>(

          (_) {},

      onError: (Object error, StackTrace stack) {},
    );

    return next;
  }

  // ==========================================
  // START LIVENESS SESSION
  // ==========================================

  Future<void> startSession(
      CameraController controller, {
        List<double>? referenceEmbedding,
      }) {
    return _enqueue(() async {

      if (_isDisposed) {
        throw StateError(
          'Liveness camera service disposed',
        );
      }

      if (!controller.value.isInitialized) {
        throw StateError(
          'Camera is not initialized',
        );
      }

      await _stopInternal();

      if (controller.value.isStreamingImages) {
        throw StateError(
          'Camera already has an active image stream',
        );
      }

      _requireIdentityValidation =
          referenceEmbedding != null;

      _lastCompletedChallenges = 0;

      try {

        // Initialize identity validation only
        // for combined biometric verification.
        bool identityCheckedOnCurrentFrame = false;
        if (_requireIdentityValidation) {

          await _embeddingService.initialize();

          _identityService.startSession(
            referenceEmbedding!,
          );
        }

        _cameraController = controller;

        _generation++;

        final generation = _generation;

        _isRunning = true;

        _lastProcessedFrame = null;

        _frameClock
          ..reset()
          ..start();

        final initialResult =
        _livenessService.startSession();

        _publishResult(initialResult);

        await controller.startImageStream(
              (CameraImage image) {
            _handleFrame(
              image,
              generation,
            );
          },
        );

        _sessionTimer = Timer(
          LivenessConfig.sessionTimeout,
              () {

            if (!_isCurrent(generation)) {
              return;
            }

            final result =
            _livenessService.expireSession();

            _finishSession(
              result,
              generation,
            );
          },
        );

      } catch (error) {

        await _stopInternal();

        rethrow;
      }
    });
  }
  // ==========================================
  // HANDLE CAMERA FRAME
  // ==========================================

  void _handleFrame(

      CameraImage image,

      int generation,

      ) {

    if (!_isCurrent(generation) ||
        _isProcessing) {

      return;
    }

    final elapsed = _frameClock.elapsed;

    final previousFrame = _lastProcessedFrame;

    if (previousFrame != null &&

        elapsed - previousFrame <
            LivenessConfig.minimumFrameInterval) {

      return;
    }

    _lastProcessedFrame = elapsed;

    _isProcessing = true;

    _frameTask = _processFrame(
      image,
      generation,
    );
  }

  // ==========================================
  // PROCESS FACE DETECTION
  // ==========================================

  Future<void> _processFrame(
      CameraImage image,
      int generation,
      ) async {

    try {

      final controller = _cameraController;

      if (controller == null ||
          !_isCurrent(generation)) {
        return;
      }

      // ======================================
      // STEP 1: CONVERT FRAME FOR ML KIT
      // ======================================

      final inputImage =
      _frameService.convertImage(
        image: image,
        controller: controller,
      );

      if (inputImage == null) {

        _finishWithError(
          'Unsupported camera image format',
          generation,
        );

        return;
      }

      // ======================================
      // STEP 2: DETECT FACE
      // ======================================

      final faces =
      await _faceDetector.processImage(
        inputImage,
      );

      if (!_isCurrent(generation)) {
        return;
      }

      // Process movement before expensive embedding inference.
      if (_requireIdentityValidation && faces.length != 1) {
        _finishWithError('Exactly one face must remain visible', generation);
        return;
      }

      final result = _livenessService.processFaces(faces);
      if (result.isFailed || result.isExpired) {
        _finishSession(result, generation);
        return;
      }

      if (!result.isCompleted) {
        _publishResult(result);
      }

      if (_requireIdentityValidation) {
        final face = faces.first;
        final yaw = face.headEulerAngleY;
        final frontal = yaw != null && yaw.isFinite &&
            yaw.abs() <= LivenessConfig.frontYawThreshold;
        final challengeCompleted =
            result.completedChallenges > _lastCompletedChallenges;

        // Match comparable frontal poses. Tracking remains mandatory
        // throughout the turn; the identity freshness deadline still applies.
        if (frontal && (_identityService.shouldCheckIdentity ||
            challengeCompleted || result.isCompleted)) {
          final passed = await _validateFrameIdentity(
            image: image,
            inputImage: inputImage,
            face: face,
            generation: generation,
          );
          if (!passed || !_isCurrent(generation)) return;
        } else if (challengeCompleted || result.isCompleted) {
          _finishWithError('Return your face to the front and try again', generation);
          return;
        }

        if (!_identityService.isIdentityFresh) {
          _finishWithError('Face identity verification expired. Look straight and try again.', generation);
          return;
        }
        _lastCompletedChallenges = result.completedChallenges;
      }

      // ======================================
      // STEP 6: FINAL IDENTITY VALIDATION
      // ======================================

      if (result.isCompleted) {

        if (_requireIdentityValidation &&
            !_identityService.canCompleteSession) {

          _finishWithError(
            'Insufficient identity verification',
            generation,
          );

          return;
        }

        if (kDebugMode &&
            _requireIdentityValidation) {

          debugPrint(
            'Continuous identity passed: '
                '${_identityService.successfulChecks} checks',
          );
        }

        _finishSession(
          result,
          generation,
        );

      } else {

        _publishResult(result);
      }

    } catch (error) {

      if (kDebugMode) {
        debugPrint(
          'Liveness processing error: $error',
        );
      }

      if (_isCurrent(generation)) {

        _finishWithError(
          'Liveness frame processing failed',
          generation,
        );
      }

    } finally {

      _isProcessing = false;
    }
  }
  Future<bool> _validateFrameIdentity({
    required CameraImage image,
    required InputImage inputImage,
    required Face face,
    required int generation,
  }) async {

    if (!_isCurrent(generation)) {
      return false;
    }

    final metadata = inputImage.metadata;

    if (metadata == null) {

      _finishWithError(
        'Camera rotation metadata unavailable',
        generation,
      );

      return false;
    }

    final embedding =
    await _frameEmbeddingService.generateEmbedding(
      cameraImage: image,
      rotation: metadata.rotation,
      boundingBox: face.boundingBox,
    );

    if (!_isCurrent(generation)) {
      return false;
    }

    final validation =
    _identityService.validateIdentity(
      embedding,
    );

    if (kDebugMode) {

      debugPrint(
        '========== CONTINUOUS IDENTITY ==========',
      );

      debugPrint(
        'Similarity: ${validation.similarity}',
      );

      debugPrint(
        'Identity valid: ${validation.isValid}',
      );

      debugPrint(
        'Successful checks: '
            '${_identityService.successfulChecks}',
      );

      debugPrint(
        '=========================================',
      );
    }

    if (!validation.isValid) {

      _finishWithError(
        validation.message,
        generation,
      );

      return false;
    }

    return true;
  }
  // ==========================================
  // COMPLETE OR FAIL SESSION
  // ==========================================

  void _finishSession(

      LivenessResult result,

      int generation,

      ) {

    if (!_isCurrent(generation)) {
      return;
    }

    _isRunning = false;

    _sessionTimer?.cancel();

    _publishResult(result);

    _scheduleStop(generation);
  }

  void _finishWithError(

      String message,

      int generation,

      ) {

    if (!_isCurrent(generation)) {
      return;
    }

    _isRunning = false;

    _sessionTimer?.cancel();

    if (!_errorController.isClosed) {

      _errorController.add(message);
    }

    _scheduleStop(generation);
  }

  void _scheduleStop(int generation) {

    unawaited(

      _enqueue(() async {

        if (generation == _generation) {

          await _stopInternal();
        }

      }).catchError((Object error) {

        if (!_errorController.isClosed) {

          _errorController.add(
            'Unable to stop camera stream',
          );
        }
      }),
    );
  }

  // ==========================================
  // VALIDATE CURRENT SESSION
  // ==========================================

  bool _isCurrent(int generation) {

    return !_isDisposed &&

        _isRunning &&

        generation == _generation;
  }

  void _publishResult(
      LivenessResult result,
      ) {

    if (!_isDisposed &&
        !_resultController.isClosed) {

      _resultController.add(result);
    }
  }

  // ==========================================
  // STOP SESSION
  // ==========================================

  Future<void> stopSession() {

    return _enqueue(_stopInternal);
  }

  Future<void> _stopInternal() async {

    _isRunning = false;

    _generation++;

    _sessionTimer?.cancel();

    _sessionTimer = null;

    _frameClock.stop();

    final controller = _cameraController;

    try {

      if (controller != null &&
          controller.value.isInitialized &&
          controller.value.isStreamingImages) {

        await controller.stopImageStream();
      }

    } finally {

      try {

        await _frameTask;

      } finally {

        _frameTask = null;

        _cameraController = null;

        _isProcessing = false;

        _lastProcessedFrame = null;

        _lastCompletedChallenges = 0;

        _requireIdentityValidation = false;

        _livenessService.reset();

        _identityService.reset();
      }
    }
  }
  // ==========================================
  // DISPOSE
  // ==========================================

  Future<void> dispose() {

    return _enqueue(() async {

      if (_isDisposed) return;

      _isDisposed = true;

      try {

        await _stopInternal();

      } finally {

        try {

          await _faceDetector.close();

        } finally {

          try {

            _identityService.dispose();

            _embeddingService.dispose();

          } finally {

            await _resultController.close();

            await _errorController.close();
          }
        }
      }
    });
  }
}
