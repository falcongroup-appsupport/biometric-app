
import 'dart:io';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../biometric_verification/services/camera_frame_converter.dart';

import 'face_embedding_service.dart';

class CameraFrameEmbeddingService {

  final CameraFrameConverter _frameConverter =
  CameraFrameConverter();

  final FaceEmbeddingService _embeddingService;

  CameraFrameEmbeddingService({
    required FaceEmbeddingService embeddingService,
  }) : _embeddingService = embeddingService;

  bool _isProcessing = false;

  bool get isProcessing => _isProcessing;

  // ==========================================
  // GENERATE EMBEDDING FROM CAMERA FRAME
  // ==========================================

  Future<List<double>> generateEmbedding({
    required CameraImage cameraImage,
    required InputImageRotation rotation,
    required Rect boundingBox,
  }) async {

    if (!_embeddingService.isInitialized) {
      throw StateError(
        'Embedding model not initialized',
      );
    }

    if (_isProcessing) {
      throw StateError(
        'Camera frame processing already running',
      );
    }

    _isProcessing = true;

    final stopwatch = Stopwatch()..start();

    Directory? temporaryDirectory;
    FaceDetector? faceDetector;

    try {

      // ======================================
      // STEP 1: VALIDATE ORIGINAL FACE
      // ======================================

      if (boundingBox.width < 70 ||
          boundingBox.height < 70) {

        throw StateError(
          'Face is too small',
        );
      }

      // ======================================
      // STEP 2: CONVERT FRAME TO RGB
      // ======================================

      final rgbImage = _frameConverter.convert(
        image: cameraImage,
        rotation: rotation,
      );

      // ======================================
      // STEP 3: CREATE TEMPORARY JPEG
      // ======================================

      temporaryDirectory =
      await Directory.systemTemp.createTemp(
        'falcon_face_',
      );

      final temporaryFile = File(
        '${temporaryDirectory.path}/frame.jpg',
      );

      final jpegBytes = img.encodeJpg(
        rgbImage,
        quality: 95,
      );

      await temporaryFile.writeAsBytes(
        jpegBytes,
      );

      // ======================================
      // STEP 4: DETECT FACE FROM JPEG
      // ======================================

      faceDetector = FaceDetector(
        options: FaceDetectorOptions(
          performanceMode: FaceDetectorMode.fast,
          enableLandmarks: true,
          minFaceSize: 0.10,
        ),
      );

      final inputImage =
      InputImage.fromFilePath(
        temporaryFile.path,
      );

      final faces =
      await faceDetector.processImage(
        inputImage,
      );

      if (faces.isEmpty) {
        throw StateError(
          'No face detected in converted frame',
        );
      }

      if (faces.length != 1) {
        throw StateError(
          'Only one face is allowed',
        );
      }

      // ======================================
      // STEP 5: USE NEW BOUNDING BOX
      // ======================================

      final detectedFace = faces.first;

      final correctedBoundingBox =
          detectedFace.boundingBox;

      if (correctedBoundingBox.width < 70 ||
          correctedBoundingBox.height < 70) {

        throw StateError(
          'Detected face is too small',
        );
      }

      final imageBounds = Rect.fromLTWH(
        0,
        0,
        rgbImage.width.toDouble(),
        rgbImage.height.toDouble(),
      );

      if (!imageBounds.overlaps(
        correctedBoundingBox,
      )) {

        throw StateError(
          'Invalid corrected face coordinates',
        );
      }

      // ======================================
      // STEP 6: REUSE EXISTING FACE RECOGNITION
      // ======================================

      final embedding =
      await _embeddingService.generateEmbedding(
        temporaryFile.path,
        boundingBox: correctedBoundingBox,
      );

      // ======================================
      // STEP 7: VALIDATE EMBEDDING
      // ======================================

      if (embedding.length !=
          FaceEmbeddingService.embeddingSize) {

        throw StateError(
          'Invalid frame embedding dimension',
        );
      }

      double squaredNorm = 0.0;

      for (final value in embedding) {

        if (!value.isFinite ||
            value.abs() > 1.000001) {

          throw StateError(
            'Invalid frame embedding value',
          );
        }

        squaredNorm += value * value;
      }

      if ((squaredNorm - 1.0).abs() > 0.001) {

        throw StateError(
          'Frame embedding is not normalized',
        );
      }

      stopwatch.stop();

      // ======================================
      // STEP 8: DEBUG INFORMATION
      // ======================================

      if (kDebugMode) {

        debugPrint(
          '========== FRAME EMBEDDING ==========',
        );

        debugPrint(
          'Processing method: JPEG recognition',
        );

        debugPrint(
          'Raw frame: '
              '${cameraImage.width} x '
              '${cameraImage.height}',
        );

        debugPrint(
          'RGB frame: '
              '${rgbImage.width} x '
              '${rgbImage.height}',
        );

        debugPrint(
          'Rotation: $rotation',
        );

        debugPrint(
          'Original bounding box: $boundingBox',
        );

        debugPrint(
          'Corrected bounding box: '
              '$correctedBoundingBox',
        );

        debugPrint(
          'Yaw: ${detectedFace.headEulerAngleY}',
        );

        debugPrint(
          'Pitch: ${detectedFace.headEulerAngleX}',
        );

        debugPrint(
          'Features: ${embedding.length}',
        );

        debugPrint(
          'Processing time: '
              '${stopwatch.elapsedMilliseconds} ms',
        );

        debugPrint(
          '=====================================',
        );
      }

      return embedding;

    } finally {

      // ======================================
      // STEP 9: RELEASE TEMPORARY RESOURCES
      // ======================================

      try {

        if (faceDetector != null) {
          await faceDetector.close();
        }

      } finally {

        try {

          if (temporaryDirectory != null &&
              await temporaryDirectory.exists()) {

            await temporaryDirectory.delete(
              recursive: true,
            );
          }

        } finally {

          _isProcessing = false;
        }
      }
    }
  }
}
