
import 'dart:ui';

import 'package:flutter/foundation.dart';
import '../../biometric_verification/services/normalized_camera_frame.dart';

import 'package:dio/dio.dart';
import 'package:falcon_biometrics/features/anti_spoofing/config/anti_spoofing_config.dart';
import 'package:falcon_biometrics/features/anti_spoofing/services/anti_spoofing_service.dart';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../../core/config/api_config.dart';

import '../../../core/network/api_client.dart';

import '../../../core/network/api_exception.dart';

import '../models/central_recognition_result.dart';

import 'face_embedding_service.dart';

class CentralRecognitionService {

  static const String modelVersion =
      'qualcomm-mobilefacenet-aligned-v2';

  final Dio _dio = ApiClient.instance.dio;
  final AntiSpoofingService _antiSpoofingService =
  AntiSpoofingService();
  final FaceEmbeddingService _embeddingService =
  FaceEmbeddingService();

  final FaceDetector _faceDetector = FaceDetector(

    options: FaceDetectorOptions(

      performanceMode:
      FaceDetectorMode.fast,

      enableLandmarks: true,

      minFaceSize: 0.05,
    ),
  );

  bool _isInitialized = false;

  bool _isProcessing = false;

  bool _isDisposed = false;

  // ==========================================
  // INITIALIZE
  // ==========================================

  Future<void> initialize() async {
    if (_isDisposed) {
      throw StateError(
        'Recognition service disposed',
      );
    }

    if (_isInitialized) return;

    await _antiSpoofingService.initialize();

    await _embeddingService.initialize();

    _isInitialized = true;
  }

  // ==========================================
  // RECOGNIZE EMPLOYEE
  // ==========================================

  Future<CentralRecognitionResult> recognizeEmployee(
      String imagePath,
      ) async {
    return _recognizeEmployee(
      inputImage: InputImage.fromFilePath(imagePath),
      imagePath: imagePath,
    );
  }

  Future<CentralRecognitionResult> recognizeFrame(
    NormalizedCameraFrame frame,
  ) {
    return _recognizeEmployee(
      inputImage: frame.input,
      normalizedFrame: frame,
    );
  }

  Future<CentralRecognitionResult> _recognizeEmployee({
    required InputImage inputImage,
    String? imagePath,
    NormalizedCameraFrame? normalizedFrame,
  }) async {
    if (_isDisposed || !_isInitialized) {
      throw StateError(
        'Recognition service is not initialized',
      );
    }

    if (_isProcessing) {
      throw const ApiException(
        'Recognition already in progress',
      );
    }

    _isProcessing = true;

    try {
      // ======================================
      // STEP 1: DETECT FACE
      // ======================================

      final faces = await _faceDetector.processImage(inputImage);
      if (normalizedFrame != null) {
        debugPrint('[IOS RECOGNITION] faces=${faces.length}');
      }

      if (faces.isEmpty) {
        return _notRecognized(
          'No face detected',
        );
      }

      if (faces.length != 1) {
        return _notRecognized(
          'Only one face is allowed',
        );
      }

      final face = faces.first;

      final Rect boundingBox =
          face.boundingBox;

      // ======================================
      // STEP 2: VALIDATE FACE SIZE
      // ======================================

      if (boundingBox.width < 70 ||
          boundingBox.height < 70) {
        return _notRecognized(
          'Move closer to the camera',
        );
      }

      // ======================================
      // STEP 3: ANTI-SPOOFING VALIDATION
      // ======================================

      final livenessResult =
      await _antiSpoofingService.checkLiveness(
        imagePath: imagePath,
        image: normalizedFrame?.image,
        boundingBox: boundingBox,
      );

      final liveScore = livenessResult.liveScore;

      final bool livenessPassed =
          livenessResult.isLive &&
              liveScore.isFinite &&
              liveScore <= 1.0 &&
              liveScore >= AntiSpoofingConfig.liveThreshold;

      print('========== RECOGNITION LIVENESS ==========');

      print('Live score: $liveScore');

      print('Spoof score: ${livenessResult.spoofScore}');

      print('Liveness passed: $livenessPassed');

      print('==========================================');

      if (!livenessPassed) {
        return _notRecognized(
          'Liveness verification failed. '
              'Please use your real face.',
        );
      }

      // ======================================
      // STEP 4: GENERATE FACE EMBEDDING
      // ======================================

      final embedding = normalizedFrame != null
          ? await _embeddingService.generateEmbeddingFromImage(
              image: normalizedFrame.image,
              boundingBox: boundingBox,
              normalizedFrame: normalizedFrame,
            )
          : await _embeddingService.generateEmbedding(
              imagePath!,
              boundingBox: boundingBox,
            );
      if (normalizedFrame != null) {
        debugPrint('[IOS RECOGNITION] Embedding generated: ${embedding.length} features');
      }

      // ======================================
      // STEP 5: VALIDATE EMBEDDING
      // ======================================

      if (!_isValidEmbedding(embedding)) {
        throw const ApiException(
          'Invalid generated face embedding',
        );
      }

      // ======================================
      // STEP 6: CALL CENTRAL RECOGNITION API
      // ======================================

      return await recognizeEmbedding(
        embedding,
      );

    } finally {
      _isProcessing = false;
    }
  }

  // ==========================================
  // SEND EMBEDDING TO SPRING BOOT
  // ==========================================

  Future<CentralRecognitionResult> recognizeEmbedding(
      List<double> embedding,
      ) async {

    if (_isDisposed) {
      throw StateError('Recognition service disposed');
    }

    if (!_isValidEmbedding(embedding)) {

      throw const ApiException(
        'Invalid biometric embedding',
      );
    }

    try {

      final response = await _dio.post(

        ApiConfig.faceRecognition,

        data: {

          'modelVersion': modelVersion,

          'embedding': embedding,
        },
      );

      final body = response.data;

      if (body is! Map ||
          body['success'] != true ||
          body['data'] is! Map) {

        throw const ApiException(
          'Invalid recognition response',
        );
      }

      final result =
      CentralRecognitionResult.fromJson(

        Map<String, dynamic>.from(
          body['data'],
        ),
      );

      if (result.recognized &&
          (result.employeeId == null ||
              result.employeeCode == null ||
              result.fullName == null)) {

        throw const ApiException(
          'Incomplete recognized employee details',
        );
      }

      return result;

    } on DioException catch (error) {

      throw ApiException.fromDioException(error);
    }
  }

  // ==========================================
  // VALIDATE EMBEDDING
  // ==========================================

  bool _isValidEmbedding(
      List<double> embedding,
      ) {

    if (embedding.length != 128) {
      return false;
    }

    double squaredNorm = 0;

    for (final value in embedding) {

      if (!value.isFinite ||
          value.abs() > 1.000001) {

        return false;
      }

      squaredNorm += value * value;
    }

    return (squaredNorm - 1.0).abs() <= 0.001;
  }

  // ==========================================
  // LOCAL VALIDATION FAILURE
  // ==========================================

  CentralRecognitionResult _notRecognized(
      String message,
      ) {

    return CentralRecognitionResult(

      recognized: false,

      processingTimeMs: 0,

      message: message,
    );
  }

  // ==========================================
  // DISPOSE
  // ==========================================

  Future<void> dispose() async {
    if (_isDisposed) return;

    if (_isProcessing) {
      throw StateError(
        'Wait for recognition to finish before disposal',
      );
    }

    _isDisposed = true;

    _isInitialized = false;

    try {
      await _faceDetector.close();

    } finally {
      try {
        _embeddingService.dispose();

      } finally {
        _antiSpoofingService.dispose();
      }
    }
  }
}
