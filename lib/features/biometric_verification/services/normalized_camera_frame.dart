import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;

import 'camera_frame_converter.dart';

class NormalizedCameraFrame {
  final img.Image image;
  final InputImage input;
  final int rotation;

  NormalizedCameraFrame(
      this.image,
      this.input,
      this.rotation,
      );
}

class NormalizedCameraFrameService {
  final _converter = CameraFrameConverter();

  static const orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  NormalizedCameraFrame convert(
      CameraImage frame,
      CameraController controller,
      ) {
    // ==========================================
    // IOS CAMERA PROCESSING
    // ==========================================

    if (Platform.isIOS) {
      return _convertIOS(frame, controller);
    }

    // ==========================================
    // ANDROID CAMERA PROCESSING
    // ==========================================

    final sensor =
        controller.description.sensorOrientation;

    final device =
    orientations[controller.value.deviceOrientation]!;

    final degrees = (
        sensor +
            (
                controller.description.lensDirection ==
                    CameraLensDirection.front
                    ? device
                    : -device
            ) +
            360
    ) % 360;

    final rotation =
    InputImageRotationValue.fromRawValue(degrees);

    if (rotation == null) {
      throw StateError(
        'Unsupported sensor rotation: $degrees',
      );
    }

    final image = _converter.convert(
      image: frame,
      rotation: rotation,
    );

    return fromUprightImage(image, degrees);
  }

  // ==========================================
  // DIRECT IOS BGRA8888 PROCESSING
  // ==========================================

  NormalizedCameraFrame _convertIOS(
      CameraImage frame,
      CameraController controller,
      ) {
    if (frame.format.group !=
        ImageFormatGroup.bgra8888) {
      throw StateError(
        'Unsupported iOS format: ${frame.format.group}',
      );
    }

    if (frame.planes.length != 1) {
      throw StateError(
        'Invalid iOS plane count: ${frame.planes.length}',
      );
    }

    final plane = frame.planes.first;

    final width = frame.width;
    final height = frame.height;

    final stride = plane.bytesPerRow;

    if (stride < width * 4 ||
        plane.bytes.length < stride * height) {
      throw StateError('Invalid iOS BGRA buffer');
    }

    // This test targets the observed upright
    // portrait camera stream (720 x 1280).

    if (width > height ||
        controller.value.deviceOrientation !=
            DeviceOrientation.portraitUp) {
      throw StateError(
        'Keep the iPhone upright in portrait mode',
      );
    }

    // Preserve the original camera buffer
    // when passing the frame to ML Kit.

    final input = InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(
          width.toDouble(),
          height.toDouble(),
        ),
        rotation: InputImageRotation.rotation0deg,
        format: InputImageFormat.bgra8888,
        bytesPerRow: stride,
      ),
    );

    // RGB image remains available for biometric
    // processing and attendance photography.

    final rgbImage = _converter.convert(
      image: frame,
      rotation: InputImageRotation.rotation0deg,
    );

    debugPrint(
      '[IOS CAMERA] '
          'width=$width, '
          'height=$height, '
          'stride=$stride, '
          'bytes=${plane.bytes.length}, '
          'format=${frame.format.group}, '
          'sensor=${controller.description.sensorOrientation}, '
          'rotation=0',
    );

    return NormalizedCameraFrame(
      rgbImage,
      input,
      0,
    );
  }

  // ==========================================
  // NORMALIZED IMAGE PROCESSING
  // ==========================================

  NormalizedCameraFrame fromUprightImage(
      img.Image image, [
        int degrees = 0,
      ]) {
    if (image.width.isOdd || image.height.isOdd) {
      image = img.copyCrop(
        image,
        x: 0,
        y: 0,
        width: image.width & ~1,
        height: image.height & ~1,
      );
    }

    final w = image.width;
    final h = image.height;

    final bytes = Uint8List(
      Platform.isIOS
          ? w * h * 4
          : w * h * 3 ~/ 2,
    );

    int clamp(num value) =>
        value.round().clamp(0, 255).toInt();

    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final p = image.getPixel(x, y);

        if (Platform.isIOS) {
          final i = (y * w + x) * 4;

          bytes[i] = p.b.toInt();
          bytes[i + 1] = p.g.toInt();
          bytes[i + 2] = p.r.toInt();
          bytes[i + 3] = 255;
        } else {
          bytes[y * w + x] = clamp(
            16 + .257 * p.r +
                .504 * p.g + .098 * p.b,
          );

          if (x.isEven && y.isEven) {
            double r = 0;
            double g = 0;
            double b = 0;

            for (var dy = 0; dy < 2; dy++) {
              for (var dx = 0; dx < 2; dx++) {
                final q = image.getPixel(
                  x + dx,
                  y + dy,
                );

                r += q.r / 4;
                g += q.g / 4;
                b += q.b / 4;
              }
            }

            final i = w * h + (y ~/ 2) * w + x;

            bytes[i] = clamp(
              128 + .439 * r -
                  .368 * g - .071 * b,
            );

            bytes[i + 1] = clamp(
              128 - .148 * r -
                  .291 * g + .439 * b,
            );
          }
        }
      }
    }

    return NormalizedCameraFrame(
      image,
      InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: Size(
            w.toDouble(),
            h.toDouble(),
          ),
          rotation: InputImageRotation.rotation0deg,
          format: Platform.isIOS
              ? InputImageFormat.bgra8888
              : InputImageFormat.nv21,
          bytesPerRow: Platform.isIOS
              ? w * 4
              : w,
        ),
      ),
      degrees,
    );
  }
}