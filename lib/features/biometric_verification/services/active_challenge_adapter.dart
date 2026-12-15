import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

import '../../liveness/config/liveness_config.dart';
import '../../liveness/models/liveness_result.dart';
import '../../liveness/services/liveness_camera_service.dart';

class ActiveChallengeAdapter {

  final LivenessCameraService _service =
  LivenessCameraService();

  Completer<bool>? _completion;

  bool _running = false;

  bool _disposed = false;

  // ==========================================
  // RUN ACTIVE LIVENESS
  // ==========================================

  Future<bool> run({
    required CameraController controller,
    required List<double> referenceEmbedding,
    required void Function(LivenessResult) onResult,
  }) async {

    if (_disposed || _running) {
      throw StateError(
        'Active challenge service unavailable',
      );
    }

    _running = true;

    final completion = Completer<bool>();

    _completion = completion;

    StreamSubscription<LivenessResult>?
    resultSubscription;

    StreamSubscription<String>?
    errorSubscription;

    Timer? timer;

    void finish(bool passed) {
      if (!completion.isCompleted) {
        completion.complete(passed);
      }
    }

    try {

      resultSubscription =
          _service.results.listen(
                (result) {

              if (completion.isCompleted) return;

              try {
                onResult(result);
              } catch (_) {
                finish(false);
                return;
              }

              if (result.isCompleted) {

                finish(true);

              } else if (
              result.isFailed ||
                  result.isExpired) {

                finish(false);
              }
            },

            onError: (Object error) {
              finish(false);
            },
          );

      errorSubscription =
          _service.errors.listen(
                (message) {
              debugPrint('Active liveness failed: $message');
              finish(false);
            },

            onError: (Object error) {
              finish(false);
            },
          );

      timer = Timer(
        LivenessConfig.sessionTimeout,
            () => finish(false),
      );

      // IMPORTANT:
      // Forward the initial reference embedding.

      await _service.startSession(
        controller,
        referenceEmbedding: referenceEmbedding,
      );

      return await completion.future;

    } finally {

      timer?.cancel();

      try {

        await _service.stopSession();

      } finally {

        try {

          await resultSubscription?.cancel();

        } finally {

          try {

            await errorSubscription?.cancel();

          } finally {

            _completion = null;

            _running = false;
          }
        }
      }
    }
  }

  // ==========================================
  // CANCEL SESSION
  // ==========================================

  void cancel() {

    final completion = _completion;

    if (completion != null &&
        !completion.isCompleted) {

      completion.complete(false);
    }
  }

  // ==========================================
  // DISPOSE
  // ==========================================

  Future<void> dispose() async {

    if (_disposed) return;

    if (_running) {

      throw StateError(
        'Cancel and wait for active challenge',
      );
    }

    _disposed = true;

    await _service.dispose();
  }
}