import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

class CameraService {
  Future<CameraController> initializeCamera() async {
    final cameras = await availableCameras();
    final front = cameras.where((c) => c.lensDirection == CameraLensDirection.front);
    if (front.isEmpty) throw StateError('Front camera is unavailable');
    Object? lastError;
    for (final camera in front) {
      for (final preset in [ResolutionPreset.high, ResolutionPreset.medium]) {
        final controller = CameraController(camera, preset, enableAudio: false,
          imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888);
        try {
          await controller.initialize();
          debugPrint('Camera ready: preset=$preset, preview=${controller.value.previewSize}, sensor=${camera.sensorOrientation}');
          return controller;
        } catch (e) {
          lastError = e;
          await controller.dispose();
          if (e is CameraException && e.code.toLowerCase().contains('access')) rethrow;
        }
      }
    }
    throw StateError('Unable to initialize front camera: $lastError');
  }
}
