import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

import '../../biometric_verification/services/normalized_camera_frame.dart';

/// Captures a fresh iOS stream frame without using a temporary photo file.
/// The caller owns the controller and must serialize capture and disposal.
class IosFrameCaptureService {
  final _normalizer = NormalizedCameraFrameService();

  Future<NormalizedCameraFrame> capture(CameraController controller) async {
    if (!Platform.isIOS) {
      throw StateError('This capture service is for iOS only');
    }
    if (!controller.value.isInitialized ||
        controller.value.isTakingPicture ||
        controller.value.isStreamingImages) {
      throw StateError('Camera is not ready for a new capture');
    }

    final firstFrame = Completer<CameraImage>();
    try {
      await controller.startImageStream((frame) {
        if (!firstFrame.isCompleted) {
          firstFrame.complete(frame);
        }
      });

      final frame = await firstFrame.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () => throw StateError('No camera frame received. Try again.'),
      );

      final normalized = _normalizer.convert(frame, controller);
      debugPrint('[IOS BIOMETRICS] Frame ready: '
          '${normalized.image.width}x${normalized.image.height}');
      return normalized;
    } finally {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    }
  }
}
