import 'package:image/image.dart' as img;

import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../config/anti_spoofing_config.dart';
import '../models/anti_spoofing_result.dart';

import 'anti_spoofing_model_service.dart';
import 'anti_spoofing_preprocessing_service.dart';

class AntiSpoofingService {

  final AntiSpoofingModelService _modelService =
  AntiSpoofingModelService();

  final AntiSpoofingPreprocessingService
  _preprocessingService =
  AntiSpoofingPreprocessingService();

  bool _isProcessing = false;

  bool _isInitializing = false;

  bool _isDisposed = false;

  bool get isProcessing => _isProcessing;

  bool get isInitialized =>
      !_isDisposed && _modelService.isInitialized;


  // ==========================================
  // INITIALIZE
  // ==========================================

  Future<void> initialize() async {

    if (_isDisposed) {

      throw StateError(
        'Anti-spoofing service disposed',
      );
    }

    if (isInitialized) return;

    if (_isInitializing) {

      throw StateError(
        'Model initialization in progress',
      );
    }

    _isInitializing = true;

    try {

      await _modelService.initialize();

    } finally {

      _isInitializing = false;
    }
  }


  // ==========================================
  // CHECK FACE LIVENESS
  // ==========================================

  Future<AntiSpoofingResult> checkLiveness({

    String? imagePath,
    img.Image? image,

    required Rect boundingBox,

  }) async {

    if (!isInitialized) {

      throw StateError(
        'Anti-spoofing service not initialized',
      );
    }

    if (_isProcessing) {

      throw StateError(
        'Anti-spoofing already processing',
      );
    }

    _isProcessing = true;

    final stopwatch = Stopwatch()..start();

    try {

      // 1. Prepare image

      if ((imagePath == null) == (image == null)) {
        throw ArgumentError('Provide exactly one image source');
      }
      final input = image != null
          ? _preprocessingService.prepareImage(image: image, boundingBox: boundingBox)
          : await _preprocessingService.prepareInput(imagePath: imagePath!, boundingBox: boundingBox);

      // 2. Run model

      final scores =
      _modelService.predict(input);


      // 3. Extract live and spoof scores

      final liveScore =
      scores[AntiSpoofingConfig.liveClassIndex];

      final spoofScore =
          scores[0] + scores[2];


      // 4. Find highest scoring class

      int predictedClass = 0;

      for (int i = 1; i < scores.length; i++) {

        if (scores[i] >
            scores[predictedClass]) {

          predictedClass = i;
        }
      }


      // 5. Apply classification rules

      final bool isLive =

          predictedClass ==
              AntiSpoofingConfig.liveClassIndex &&

              liveScore >=
                  AntiSpoofingConfig.liveThreshold;

      stopwatch.stop();


      // 6. Prepare result

      final result = AntiSpoofingResult(

        isLive: isLive,

        liveScore: liveScore,

        spoofScore: spoofScore,

        predictedClass: predictedClass,

        scores: scores,

        processingTimeMs:
        stopwatch.elapsedMilliseconds,

        message: isLive

            ? 'Passive liveness check passed'

            : 'Spoof suspected or insufficient '
            'liveness confidence',
      );


      // 7. Debug output

      if (kDebugMode) {

        debugPrint(
          '========== ANTI-SPOOFING RESULT ==========',
        );

        debugPrint(
          'Class 0: ${scores[0].toStringAsFixed(6)}',
        );

        debugPrint(
          'Class 1: ${scores[1].toStringAsFixed(6)}',
        );

        debugPrint(
          'Class 2: ${scores[2].toStringAsFixed(6)}',
        );

        debugPrint(
          'Live score: '
              '${result.livePercentage.toStringAsFixed(2)}%',
        );

        debugPrint(
          'Spoof score: '
              '${result.spoofPercentage.toStringAsFixed(2)}%',
        );

        debugPrint(
          'Predicted class: $predictedClass',
        );

        debugPrint(
          'Status: ${result.status}',
        );

        debugPrint(
          'Processing: '
              '${result.processingTimeMs} ms',
        );

        debugPrint(
          '==========================================',
        );
      }

      return result;

    } finally {

      _isProcessing = false;
    }
  }


  // ==========================================
  // DISPOSE
  // ==========================================

  void dispose() {

    if (_isProcessing || _isInitializing) {

      throw StateError(
        'Cannot dispose while processing',
      );
    }

    if (_isDisposed) return;

    _modelService.dispose();

    _isDisposed = true;
  }
}
