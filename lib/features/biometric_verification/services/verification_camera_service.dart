import 'dart:io';

import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../config/verification_config.dart';
import '../models/verification_capture.dart';

class FaceCaptureQualityException implements Exception {
  final String message;
  const FaceCaptureQualityException(this.message);
  @override
  String toString() => message;
}

class VerificationCameraService {
  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.accurate,
      enableLandmarks: true,
      enableTracking: true,
      minFaceSize: 0.05,
    ),
  );
  final Set<String> _temporaryImages = {};

  bool _isCapturing = false;
  bool _disposed = false;

  Future<VerificationCapture> captureFace({
    required CameraController controller,
    bool attendanceMode = false,
  }) async {
    if (_disposed) {
      throw StateError('Camera service disposed');
    }

    if (_isCapturing) {
      throw StateError('Capture already running');
    }

    if (!controller.value.isInitialized) {
      throw StateError('Camera is not initialized');
    }

    if (controller.value.isStreamingImages) {
      throw StateError(
        'Stop image streaming before capturing',
      );
    }

    _isCapturing = true;

    XFile? image;

    try {
      image = await controller.takePicture();

      _temporaryImages.add(image.path);

      final inputImage = InputImage.fromFilePath(
        image.path,
      );

      final faces = await _faceDetector.processImage(
        inputImage,
      );

      if (faces.isEmpty) {
        throw const FaceCaptureQualityException('No face visible.');
      }
      final ranked = faces.toList()..sort((a, b) =>
          (b.boundingBox.width * b.boundingBox.height).compareTo(
            a.boundingBox.width * a.boundingBox.height));
      final face = ranked.first;
      final box = face.boundingBox;
      if (box.width < VerificationConfig.minimumFaceSize ||
          box.height < VerificationConfig.minimumFaceSize) {
        throw const FaceCaptureQualityException('Move closer to the camera.');
      }
      if (ranked.length > 1) {
        final other = ranked[1].boundingBox;
        final area = box.width * box.height;
        final otherArea = other.width * other.height;
        if (!attendanceMode || box.overlaps(other) ||
            area < otherArea * VerificationConfig.primaryFaceAreaRatio) {
          throw const FaceCaptureQualityException(
            'Please move closer so your face is clearly in the foreground.',
          );
        }
        // Reject overlapping faces, including smaller background faces.
        if (ranked.skip(1).any((f) => box.overlaps(f.boundingBox))) {
          throw const FaceCaptureQualityException('Please keep your face unobstructed.');
        }
      }

      return VerificationCapture(
        imagePath: image.path,
        boundingBox: face.boundingBox,
        capturedAt: DateTime.now().toUtc(),
      );

    } catch (error) {
      if (image != null) {
        await deleteCapture(image.path);
      }

      rethrow;

    } finally {
      _isCapturing = false;
    }
  }

  Future<void> deleteCapture(String imagePath) async {
    try {
      final file = File(imagePath);

      if (await file.exists()) {
        await file.delete();
      }

      _temporaryImages.remove(imagePath);

    } catch (_) {
      // Retain path for another cleanup attempt.
    }
  }

  Future<void> clearCaptures() async {
    final paths = List<String>.from(
      _temporaryImages,
    );

    for (final path in paths) {
      await deleteCapture(path);
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;

    _disposed = true;

    try {
      await clearCaptures();
    } finally {
      await _faceDetector.close();
    }
  }
}