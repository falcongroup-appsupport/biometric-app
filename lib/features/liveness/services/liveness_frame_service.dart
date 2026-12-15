
import 'dart:io';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class LivenessFrameService {

  static const Map<DeviceOrientation, int>
  _orientations = {

    DeviceOrientation.portraitUp: 0,

    DeviceOrientation.landscapeLeft: 90,

    DeviceOrientation.portraitDown: 180,

    DeviceOrientation.landscapeRight: 270,
  };

  // ==========================================
  // CONVERT CAMERA IMAGE
  // ==========================================

  InputImage? convertImage({

    required CameraImage image,

    required CameraController controller,

  }) {

    final camera = controller.description;

    final sensorOrientation =
        camera.sensorOrientation;

    InputImageRotation? rotation;

    // ==========================================
    // IOS ROTATION
    // ==========================================

    if (Platform.isIOS) {

      rotation =
          InputImageRotationValue.fromRawValue(
            sensorOrientation,
          );

      // ==========================================
      // ANDROID ROTATION
      // ==========================================

    } else if (Platform.isAndroid) {

      int? rotationCompensation =
      _orientations[
      controller.value.deviceOrientation
      ];

      if (rotationCompensation == null) {
        return null;
      }

      if (camera.lensDirection ==
          CameraLensDirection.front) {

        rotationCompensation =

            (sensorOrientation +
                rotationCompensation) % 360;

      } else {

        rotationCompensation =

            (sensorOrientation -
                rotationCompensation +
                360) % 360;
      }

      rotation =
          InputImageRotationValue.fromRawValue(
            rotationCompensation,
          );

    } else {

      return null;
    }

    if (rotation == null) {
      return null;
    }

    // ==========================================
    // VALIDATE IMAGE FORMAT
    // ==========================================

    final format =
    InputImageFormatValue.fromRawValue(
      image.format.raw,
    );

    if (format == null) {
      return null;
    }

    if (Platform.isAndroid &&
        format != InputImageFormat.nv21) {

      return null;
    }

    if (Platform.isIOS &&
        format != InputImageFormat.bgra8888) {

      return null;
    }

    // NV21 and BGRA8888 require one plane
    // for this conversion implementation.

    if (image.planes.length != 1) {
      return null;
    }

    final plane = image.planes.first;

    // ==========================================
    // CREATE ML KIT INPUT IMAGE
    // ==========================================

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
}
