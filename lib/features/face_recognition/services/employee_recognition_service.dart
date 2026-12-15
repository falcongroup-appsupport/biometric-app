
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../models/face_embedding.dart';
import '../models/face_recognition_result.dart';

import 'face_embedding_service.dart';
import 'face_matching_service.dart';
import 'face_template_storage.dart';

class EmployeeRecognitionService {
  final FaceEmbeddingService _embeddingService =
  FaceEmbeddingService();

  final FaceMatchingService _matchingService =
  FaceMatchingService();

  final FaceTemplateStorage _storage =
  FaceTemplateStorage();

  final FaceDetector _faceDetector =
  FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.fast,

      enableLandmarks: true,

      enableContours: false,

      enableClassification: false,

      enableTracking: false,

      minFaceSize: 0.05,
    ),
  );

  List<FaceEmbedding> _registeredTemplates = [];

  bool _isInitialized = false;

  bool _isProcessing = false;

  // Provisional development settings.

  static const double recognitionThreshold = 0.75;

  static const double minimumMargin = 0.08;

  bool get isInitialized => _isInitialized;

  int get templateCount =>
      _registeredTemplates.length;

  int get employeeCount =>
      _registeredTemplates
          .map(
            (template) => template.employeeCode,
      )
          .toSet()
          .length;

  // ==========================================
  // INITIALIZE RECOGNITION ENGINE
  // ==========================================

  Future<void> initialize() async {
    if (_isInitialized) return;

    await _embeddingService.initialize();

    await reloadTemplates();

    _isInitialized = true;
  }

  // ==========================================
  // LOAD COMPATIBLE TEMPLATES
  // ==========================================

  Future<void> reloadTemplates() async {
    if (_isProcessing) {
      throw StateError(
        'Recognition is currently processing',
      );
    }

    final templates =
    await _storage.getAllTemplates();

    _registeredTemplates = templates.where(
          (template) =>
      template.modelVersion ==
          FaceEmbeddingService.modelVersion &&
          template.embedding.length == 128 &&
          template.embedding.every(
                (value) => value.isFinite,
          ) &&
          template.embedding.any(
                (value) => value != 0,
          ),
    ).toList();
  }

  // ==========================================
  // RECOGNIZE EMPLOYEE
  // ==========================================

  Future<FaceRecognitionResult> recognizeEmployee(
      String imagePath,
      ) async {
    if (!_isInitialized) {
      throw StateError(
        'Recognition engine is not initialized',
      );
    }

    if (_isProcessing) {
      throw StateError(
        'Recognition is already processing',
      );
    }

    _isProcessing = true;

    final stopwatch = Stopwatch()..start();

    try {
      if (_registeredTemplates.isEmpty) {
        return FaceRecognitionResult(
          isRecognized: false,
          similarity: 0,
          message: 'No registered employees',
        );
      }

      // Detect faces.

      final inputImage =
      InputImage.fromFilePath(imagePath);

      final faces =
      await _faceDetector.processImage(
        inputImage,
      );

      if (faces.isEmpty) {
        return _failure(
          'No face detected',
          stopwatch.elapsedMilliseconds,
        );
      }

      if (faces.length > 1) {
        return _failure(
          'Only one person allowed',
          stopwatch.elapsedMilliseconds,
        );
      }

      final face = faces.first;

      if (face.boundingBox.width < 70 ||
          face.boundingBox.height < 70) {
        return _failure(
          'Move slightly closer',
          stopwatch.elapsedMilliseconds,
        );
      }

      // No strict yaw, pitch or roll restriction.
      // Partial side-facing faces are accepted
      // for embedding generation.

      final embedding =
      await _embeddingService.generateEmbedding(
        imagePath,

        boundingBox: face.boundingBox,
      );

      // Compare with registered templates.

      final result =
      _matchingService.identifyEmployee(
        capturedEmbedding: embedding,

        registeredFaces: _registeredTemplates,

        modelVersion:
        FaceEmbeddingService.modelVersion,

        threshold: recognitionThreshold,

        minimumMargin: minimumMargin,
      );

      stopwatch.stop();

      return result.withProcessingTime(
        stopwatch.elapsedMilliseconds,
      );

    } finally {
      _isProcessing = false;
    }
  }

  FaceRecognitionResult _failure(
      String message,
      int processingTime,
      ) {
    return FaceRecognitionResult(
      isRecognized: false,

      similarity: 0,

      message: message,

      processingTimeMs: processingTime,

      registeredEmployees: employeeCount,

      comparedTemplates: 0,
    );
  }

  // ==========================================
  // RELEASE RESOURCES
  // ==========================================

  Future<void> dispose() async {
    _isInitialized = false;

    _registeredTemplates = [];

    try {
      await _faceDetector.close();

    } finally {
      _embeddingService.dispose();
    }
  }
}
