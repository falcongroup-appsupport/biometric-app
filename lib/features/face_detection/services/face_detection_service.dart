import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../models/face_detection_result.dart';

class FaceDetectionService {
  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.fast,
      enableLandmarks: false,
      enableClassification: false,
      enableContours: false,
      enableTracking: true,
      minFaceSize: 0.05,
    ),
  );

  static const Map<DeviceOrientation, int> _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  // Convert live camera frame into ML Kit input image
  InputImage? _convertCameraImage(
      CameraImage image,
      CameraController controller,
      ) {
    final camera = controller.description;
    final sensorOrientation = camera.sensorOrientation;

    InputImageRotation? rotation;

    if (Platform.isIOS) {
      rotation = InputImageRotationValue.fromRawValue(
        sensorOrientation,
      );
    } else if (Platform.isAndroid) {
      var compensation = _orientations[
      controller.value.deviceOrientation
      ];

      if (compensation == null) return null;

      if (camera.lensDirection ==
          CameraLensDirection.front) {
        compensation =
            (sensorOrientation + compensation) % 360;
      } else {
        compensation =
            (sensorOrientation - compensation + 360) % 360;
      }

      rotation = InputImageRotationValue.fromRawValue(
        compensation,
      );
    }

    if (rotation == null) return null;

    var format = InputImageFormatValue.fromRawValue(
      image.format.raw,
    );

    // ML Kit requires a supported single-plane format.
    if (image.planes.length != 1) return null;

    final plane = image.planes.first;

    // Some Android CameraX implementations report
    // YUV420 even when NV21 output was requested.
    if (Platform.isAndroid &&
        format == InputImageFormat.yuv420 &&
        plane.bytes.length ==
            image.width * image.height * 3 ~/ 2) {
      format = InputImageFormat.nv21;
    }

    if (Platform.isAndroid &&
        format != InputImageFormat.nv21) {
      return null;
    }

    if (Platform.isIOS &&
        format != InputImageFormat.bgra8888) {
      return null;
    }

    if (format == null) return null;

    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(
          image.width.toDouble(),
          image.height.toDouble(),
        ),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  // Real-time face detection
  Future<FaceDetectionResult> detectCameraFrame(
      CameraImage image,
      CameraController controller,
      ) async {
    final inputImage = _convertCameraImage(
      image,
      controller,
    );

    if (inputImage == null) {
      return const FaceDetectionResult(
        isValid: false,
        faceCount: 0,
        message: 'Unsupported camera image format',
      );
    }

    return _processImage(inputImage);
  }

  // Keep previous image-based method for compatibility
  Future<FaceDetectionResult> detectFace(
      String imagePath,
      ) async {
    return _processImage(
      InputImage.fromFilePath(imagePath),
    );
  }

  // Common face detection logic
  Future<FaceDetectionResult> _processImage(
      InputImage inputImage,
      ) async {
    final faces = await _faceDetector.processImage(
      inputImage,
    );

    if (faces.isEmpty) {
      return const FaceDetectionResult(
        isValid: false,
        faceCount: 0,
        message: 'Position your face inside the camera',
      );
    }

    if (faces.length > 1) {
      return FaceDetectionResult(
        isValid: false,
        faceCount: faces.length,
        message: 'Only one person is allowed',
      );
    }

    final face = faces.first;

    if (face.boundingBox.width < 70 ||
        face.boundingBox.height < 70) {
      return const FaceDetectionResult(
        isValid: false,
        faceCount: 1,
        message: 'Move closer to the camera',
      );
    }

    // No head rotation restriction.
    // Allow tilted and partially side-facing faces.

    return const FaceDetectionResult(
      isValid: true,
      faceCount: 1,
      message: 'Face detected successfully',
    );
  }

  Future<void> dispose() async {
    await _faceDetector.close();
  }
}