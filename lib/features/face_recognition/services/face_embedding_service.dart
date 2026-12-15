import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import 'face_preprocessing_service.dart';
import '../../biometric_verification/services/normalized_camera_frame.dart';

class FaceEmbeddingService {

  Interpreter? _interpreter;

  Future<void>? _initializationTask;

  final FacePreprocessingService
  _preprocessingService =
  FacePreprocessingService();

  static const int embeddingSize = 128;

  static const String modelVersion =
      'qualcomm-mobilefacenet-aligned-v2';

  bool _isProcessing = false;

  bool _isDisposed = false;

  bool get isInitialized =>
      _interpreter != null;

  bool get isProcessing =>
      _isProcessing;

  // ==========================================
  // INITIALIZE MODEL
  // ==========================================

  Future<void> initialize() async {

    if (_isDisposed) {
      throw StateError(
        'Embedding service disposed',
      );
    }

    if (isInitialized) return;

    final existingTask = _initializationTask;

    if (existingTask != null) {
      await existingTask;
      return;
    }

    final task = _loadModel();

    _initializationTask = task;

    try {

      await task;

    } finally {

      _initializationTask = null;
    }
  }

  Future<void> _loadModel() async {

    final options = InterpreterOptions()
      ..threads = 2;

    final interpreter =
    await Interpreter.fromAsset(
      'assets/models/mobilefacenet.tflite',
      options: options,
    );

    try {

      final inputs =
      interpreter.getInputTensors();

      final outputs =
      interpreter.getOutputTensors();

      if (inputs.length != 2 ||
          outputs.length != 1) {

        throw StateError(
          'Unexpected model tensor count',
        );
      }

      for (final input in inputs) {

        if (!listEquals(
          input.shape,
          [1, 3, 112, 112],
        ) ||
            input.type != TensorType.float32) {

          throw StateError(
            'Unexpected input tensor',
          );
        }
      }

      if (!listEquals(
        outputs.first.shape,
        [2, 128],
      ) ||
          outputs.first.type !=
              TensorType.float32) {

        throw StateError(
          'Unexpected output tensor',
        );
      }

      _interpreter = interpreter;

      debugPrint(
        'MobileFaceNet loaded successfully',
      );

      printModelDetails();

    } catch (_) {

      _interpreter = null;

      interpreter.close();

      rethrow;
    }
  }

  // ==========================================
  // PRINT MODEL DETAILS
  // ==========================================

  void printModelDetails() {

    final interpreter = _interpreter;

    if (interpreter == null) {

      throw StateError(
        'Model not initialized',
      );
    }

    for (final tensor
    in interpreter.getInputTensors()) {

      debugPrint('Input: ${tensor.name}');

      debugPrint('Shape: ${tensor.shape}');

      debugPrint('Type: ${tensor.type}');
    }

    for (final tensor
    in interpreter.getOutputTensors()) {

      debugPrint('Output: ${tensor.name}');

      debugPrint('Shape: ${tensor.shape}');

      debugPrint('Type: ${tensor.type}');
    }
  }

  // ==========================================
  // GENERATE EMBEDDING FROM IMAGE FILE
  // ==========================================

  Future<List<double>> generateEmbedding(
      String faceImagePath, {
        required Rect boundingBox,
      }) async {

    _beginProcessing();

    try {

      final croppedFace =
      await _preprocessingService.cropFace(
        imagePath: faceImagePath,
        boundingBox: boundingBox,
      );

      return _runInference(croppedFace);

    } finally {

      _isProcessing = false;
    }
  }

  // ==========================================
  // GENERATE EMBEDDING FROM MEMORY
  // ==========================================

  Future<List<double>> generateEmbeddingFromImage({
    required img.Image image,
    required Rect boundingBox,
    NormalizedCameraFrame? normalizedFrame,
  }) async {

    _beginProcessing();

    try {

      final croppedFace =
      await _preprocessingService.alignFaceFromImage(
        image: image,
        boundingBox: boundingBox,
        normalizedFrame: normalizedFrame,
      );

      return _runInference(croppedFace);

    } finally {

      _isProcessing = false;
    }
  }

  // ==========================================
  // VALIDATE PROCESSING STATE
  // ==========================================

  void _beginProcessing() {

    if (_isDisposed || !isInitialized) {

      throw StateError(
        'Embedding model not initialized',
      );
    }

    if (_isProcessing) {

      throw StateError(
        'Embedding generation already running',
      );
    }

    _isProcessing = true;
  }

  // ==========================================
  // SHARED MODEL INFERENCE
  // ==========================================

  List<double> _runInference(
      img.Image croppedFace,
      ) {

    final interpreter = _interpreter;

    if (interpreter == null) {

      throw StateError(
        'Model not initialized',
      );
    }

    final stopwatch =
    Stopwatch()..start();

    final input =
    _preprocessingService.imageToTensor(
      croppedFace,
    );

    final output = List.generate(
      2,
          (_) => List<double>.filled(
        embeddingSize,
        0.0,
      ),
    );

    interpreter.runForMultipleInputs(
      [input, input],
      {0: output},
    );

    final firstEmbedding =
    _normalize(output[0]);

    final secondEmbedding =
    _normalize(output[1]);

    double difference = 0.0;

    for (int i = 0; i < embeddingSize; i++) {

      final delta =
          firstEmbedding[i] -
              secondEmbedding[i];

      difference += delta * delta;
    }

    if (sqrt(difference) > 0.001) {

      throw StateError(
        'Duplicate input consistency check failed',
      );
    }

    stopwatch.stop();

    if (kDebugMode) {

      debugPrint(
        'Embedding generated: '
            '${firstEmbedding.length} features '
            'in ${stopwatch.elapsedMilliseconds} ms',
      );
    }

    return firstEmbedding;
  }

  // ==========================================
  // L2 NORMALIZATION
  // ==========================================

  List<double> _normalize(
      List<double> embedding,
      ) {

    if (embedding.length != embeddingSize) {

      throw StateError(
        'Invalid embedding dimension',
      );
    }

    double sum = 0.0;

    for (final value in embedding) {

      if (!value.isFinite) {

        throw StateError(
          'Invalid embedding value',
        );
      }

      sum += value * value;
    }

    final magnitude = sqrt(sum);

    if (magnitude == 0 ||
        !magnitude.isFinite) {

      throw StateError(
        'Invalid embedding magnitude',
      );
    }

    return embedding
        .map((value) => value / magnitude)
        .toList();
  }

  // ==========================================
  // RELEASE MODEL
  // ==========================================

  void dispose() {

    if (_isDisposed) return;

    if (_isProcessing ||
        _initializationTask != null) {

      throw StateError(
        'Wait for embedding operation to finish',
      );
    }

    _preprocessingService.dispose();
    _interpreter?.close();

    _interpreter = null;

    _isDisposed = true;
  }
}