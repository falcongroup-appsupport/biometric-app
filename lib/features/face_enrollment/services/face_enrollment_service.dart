import 'package:google_mlkit_face_detection/'
    'google_mlkit_face_detection.dart';

import '../models/face_pose.dart';
import '../models/face_capture_result.dart';

import '../../face_recognition/services/'
    'face_embedding_service.dart';
import '../../employee_registration/models/employee.dart';

import '../../employee_registration/models/employee_registration_request.dart';

import '../../employee_registration/models/registration_status.dart';

import '../../employee_registration/services/employee_registration_service.dart';
class FaceEnrollmentService {
  double? _neutralYaw;
  final FaceEmbeddingService _embeddingService =
  FaceEmbeddingService();

  final FaceDetector _detector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.accurate,
      enableLandmarks: true,
      enableClassification: false,
      enableContours: false,
      enableTracking: false,
      minFaceSize: 0.05,
    ),
  );

  Future<void> initialize() async {
    await _embeddingService.initialize();
  }

  Future<FaceCaptureResult> captureTemplate(
      String imagePath,
      FacePose requiredPose,
      ) async {
    final stopwatch = Stopwatch()..start();

    final inputImage =
    InputImage.fromFilePath(imagePath);

    final faces = await _detector.processImage(
      inputImage,
    );

    if (faces.isEmpty) {
      throw StateError('Look at the camera');
    }

    if (faces.length > 1) {
      throw StateError('Only one person allowed');
    }

    final face = faces.first;

    if (face.boundingBox.width < 70 ||
        face.boundingBox.height < 70) {
      throw StateError('Move slightly closer');
    }

    final yaw = face.headEulerAngleY;

    if (yaw == null) {
      throw StateError('Adjust your face slightly');
    }

    // Relative poses accommodate cameras mounted beside the display.
    final pitch = face.headEulerAngleX ?? 0;
    final roll = face.headEulerAngleZ ?? 0;
    if (yaw.abs() > 40 || pitch.abs() > 30 || roll.abs() > 30) {
      throw StateError('Keep your facial features visible');
    }
    final neutral = _neutralYaw;
    final bool isValid;
    switch (requiredPose) {
      case FacePose.front:
        isValid = yaw.abs() <= 30;
        break;
      case FacePose.right:
        isValid = neutral != null && yaw <= neutral - 5;
        break;
      case FacePose.left:
        isValid = neutral != null && yaw >= neutral + 5;
        break;
    }
    if (!isValid) {
      throw StateError(requiredPose.label);
    }

    final embedding =
    await _embeddingService.generateEmbedding(
      imagePath,
      boundingBox: face.boundingBox,
    );

    if (requiredPose == FacePose.front) {
      _neutralYaw = yaw;
    }
    stopwatch.stop();

    return FaceCaptureResult(
      pose: requiredPose,
      embedding: embedding,
      yawAngle: yaw,
      pitchAngle: face.headEulerAngleX ?? 0,
      rollAngle: face.headEulerAngleZ ?? 0,
      faceWidth: face.boundingBox.width.round(),
      faceHeight: face.boundingBox.height.round(),
      processingTimeMs: stopwatch.elapsedMilliseconds,
      capturedAt: DateTime.now().toUtc(),
    );
  }

  Future<void> dispose() async {
    await _detector.close();

    _embeddingService.dispose();
  }
}