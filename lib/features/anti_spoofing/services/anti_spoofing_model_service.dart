
import 'package:flutter/foundation.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../config/anti_spoofing_config.dart';

class AntiSpoofingModelService {

  Interpreter? _interpreter;

  bool get isInitialized =>
      _interpreter != null;


  // ==========================================
  // INITIALIZE MODEL
  // ==========================================

  Future<void> initialize() async {

    if (isInitialized) return;

    final options = InterpreterOptions()
      ..threads =
          AntiSpoofingConfig.interpreterThreads;

    final interpreter =
    await Interpreter.fromAsset(

      AntiSpoofingConfig.modelPath,

      options: options,
    );

    try {

      final inputs =
      interpreter.getInputTensors();

      final outputs =
      interpreter.getOutputTensors();

      if (inputs.length != 1 ||
          outputs.length != 1) {

        throw StateError(
          'Invalid anti-spoofing tensor count',
        );
      }

      final input = inputs.first;

      final output = outputs.first;

      if (!listEquals(
        input.shape,
        [1, 3, 80, 80],
      )) {

        throw StateError(
          'Invalid input shape: ${input.shape}',
        );
      }

      if (!listEquals(
        output.shape,
        [1, 3],
      )) {

        throw StateError(
          'Invalid output shape: ${output.shape}',
        );
      }

      if (input.type != TensorType.float32 ||
          output.type != TensorType.float32) {

        throw StateError(
          'Invalid anti-spoofing tensor type',
        );
      }

      _interpreter = interpreter;

      debugPrint(
        '========== ANTI-SPOOFING MODEL ==========',
      );

      debugPrint(
        'Input shape: ${input.shape}',
      );

      debugPrint(
        'Input type: ${input.type}',
      );

      debugPrint(
        'Output shape: ${output.shape}',
      );

      debugPrint(
        'Output type: ${output.type}',
      );

      debugPrint(
        'Anti-spoofing model initialized',
      );

      debugPrint(
        '=========================================',
      );

    } catch (_) {

      interpreter.close();

      rethrow;
    }
  }


  // ==========================================
  // RUN MODEL INFERENCE
  // ==========================================

  List<double> predict(

      List<List<List<List<double>>>> input,

      ) {

    final interpreter = _interpreter;

    if (interpreter == null) {

      throw StateError(
        'Anti-spoofing model not initialized',
      );
    }

    _validateInput(input);

    final output = [

      List<double>.filled(
        AntiSpoofingConfig.outputClasses,
        0.0,
      ),
    ];

    interpreter.run(
      input,
      output,
    );

    final scores =
    List<double>.from(output.first);

    _validateOutput(scores);

    return scores;
  }


  // ==========================================
  // VALIDATE INPUT
  // ==========================================

  void _validateInput(

      List<List<List<List<double>>>> input,

      ) {

    if (input.length != 1 ||
        input.first.length != 3) {

      throw StateError(
        'Invalid input batch or channel count',
      );
    }

    for (final channel in input.first) {

      if (channel.length != 80) {

        throw StateError(
          'Invalid input height',
        );
      }

      for (final row in channel) {

        if (row.length != 80) {

          throw StateError(
            'Invalid input width',
          );
        }

        for (final value in row) {

          if (!value.isFinite ||
              value < 0 ||
              value > 255) {

            throw StateError(
              'Invalid input pixel',
            );
          }
        }
      }
    }
  }


  // ==========================================
  // VALIDATE OUTPUT
  // ==========================================

  void _validateOutput(
      List<double> scores,
      ) {

    if (scores.length !=
        AntiSpoofingConfig.outputClasses) {

      throw StateError(
        'Invalid output class count',
      );
    }

    for (final score in scores) {

      if (!score.isFinite ||
          score < 0 ||
          score > 1) {

        throw StateError(
          'Invalid anti-spoofing probability',
        );
      }
    }

    final sum = scores.fold<double>(

      0.0,

          (total, score) => total + score,
    );

    if ((sum - 1.0).abs() >
        AntiSpoofingConfig.probabilityTolerance) {

      throw StateError(
        'Model output is not a valid '
            'probability distribution',
      );
    }
  }


  // ==========================================
  // RELEASE MODEL
  // ==========================================

  void dispose() {

    _interpreter?.close();

    _interpreter = null;
  }
}
