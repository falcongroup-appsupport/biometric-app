
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../config/anti_spoofing_config.dart';

class AntiSpoofingPreprocessingService {

  // ==========================================
  // PREPARE MODEL INPUT
  // ==========================================

  Future<List<List<List<List<double>>>>> prepareInput({

    required String imagePath,

    required Rect boundingBox,

  }) async {




    // ========================================
    // 1. READ IMAGE
    // ========================================

    final file = File(imagePath);

    if (!await file.exists()) {

      throw Exception('Face image not found');
    }

    final bytes = await file.readAsBytes();

    final decodedImage = img.decodeImage(bytes);

    if (decodedImage == null) {

      throw Exception('Unable to decode face image');
    }


    // ========================================
    // 2. CORRECT IMAGE ORIENTATION
    // ========================================

    final image = img.bakeOrientation(decodedImage);


    return prepareImage(image: image, boundingBox: boundingBox);
  }

  List<List<List<List<double>>>> prepareImage({
    required img.Image image,
    required Rect boundingBox,
  }) {
    final stopwatch = Stopwatch()..start();

    // ========================================
    // 3. VALIDATE FACE BOUNDING BOX
    // ========================================

    if (!boundingBox.left.isFinite ||
        !boundingBox.top.isFinite ||
        !boundingBox.right.isFinite ||
        !boundingBox.bottom.isFinite) {

      throw Exception('Invalid face coordinates');
    }

    if (boundingBox.width <
        AntiSpoofingConfig.minimumFaceSize ||
        boundingBox.height <
            AntiSpoofingConfig.minimumFaceSize) {

      throw Exception('Face is too small');
    }

    if (boundingBox.left < 0 ||
        boundingBox.top < 0 ||
        boundingBox.right > image.width ||
        boundingBox.bottom > image.height) {

      throw Exception(
        'Face bounding box outside image boundaries',
      );
    }


    // ========================================
    // 4. CALCULATE EXPANDED FACE CROP
    // ========================================

    final crop = _calculateCrop(
      imageWidth: image.width,
      imageHeight: image.height,
      boundingBox: boundingBox,
    );


    // ========================================
    // 5. CROP FACE WITH SURROUNDING AREA
    // ========================================

    final croppedImage = img.copyCrop(

      image,

      x: crop.left.toInt(),

      y: crop.top.toInt(),

      width: crop.width.toInt(),

      height: crop.height.toInt(),
    );


    // ========================================
    // 6. RESIZE IMAGE TO 80 x 80
    // ========================================

    final resizedImage = img.copyResize(

      croppedImage,

      width: AntiSpoofingConfig.inputWidth,

      height: AntiSpoofingConfig.inputHeight,

      interpolation: img.Interpolation.linear,
    );


    // ========================================
    // 7. CONVERT IMAGE TO BGR NCHW
    // ========================================

    final input = List.generate(

      1,

          (_) => List.generate(

        AntiSpoofingConfig.inputChannels,

            (_) => List.generate(

          AntiSpoofingConfig.inputHeight,

              (_) => List<double>.filled(

            AntiSpoofingConfig.inputWidth,

            0.0,
          ),
        ),
      ),
    );

    for (
    int y = 0;
    y < AntiSpoofingConfig.inputHeight;
    y++
    ) {

      for (
      int x = 0;
      x < AntiSpoofingConfig.inputWidth;
      x++
      ) {

        final pixel = resizedImage.getPixel(x, y);

        // Channel 0: Blue

        input[0][0][y][x] =
            pixel.b.toDouble();

        // Channel 1: Green

        input[0][1][y][x] =
            pixel.g.toDouble();

        // Channel 2: Red

        input[0][2][y][x] =
            pixel.r.toDouble();
      }
    }


    // ========================================
    // 8. VALIDATE INPUT TENSOR
    // ========================================

    _validateInput(input);

    stopwatch.stop();

    debugPrint(
      '========== ANTI-SPOOFING PREPROCESSING ==========',
    );

    debugPrint(
      'Original image: ${image.width} x ${image.height}',
    );

    debugPrint(
      'Face size: '
          '${boundingBox.width} x ${boundingBox.height}',
    );

    debugPrint(
      'Crop size: ${crop.width} x ${crop.height}',
    );

    debugPrint('Resized image: 80 x 80');

    debugPrint('Channel order: BGR');

    debugPrint('Input shape: [1, 3, 80, 80]');

    debugPrint('Pixel range: 0 - 255');

    debugPrint(
      'Processing: ${stopwatch.elapsedMilliseconds} ms',
    );

    debugPrint(
      '=================================================',
    );

    return input;
  }


  // ==========================================
  // CALCULATE FACE CROP
  // ==========================================

  Rect _calculateCrop({

    required int imageWidth,

    required int imageHeight,

    required Rect boundingBox,

  }) {

    final faceWidth = boundingBox.width;

    final faceHeight = boundingBox.height;

    // Reduce scale when the expanded crop
    // cannot fit inside the original image.

    final maximumScale = math.min(

      imageWidth / faceWidth,

      imageHeight / faceHeight,
    );

    final scale = math.min(

      AntiSpoofingConfig.cropScale,

      maximumScale,
    );

    final cropWidth = math.min(

      imageWidth,

      math.max(1, (faceWidth * scale).floor()),
    );

    final cropHeight = math.min(

      imageHeight,

      math.max(1, (faceHeight * scale).floor()),
    );

    final centerX = boundingBox.center.dx;

    final centerY = boundingBox.center.dy;

    // Shift the crop inward at image boundaries.

    final left = (centerX - cropWidth / 2)
        .round()
        .clamp(0, imageWidth - cropWidth)
        .toInt();

    final top = (centerY - cropHeight / 2)
        .round()
        .clamp(0, imageHeight - cropHeight)
        .toInt();

    return Rect.fromLTWH(

      left.toDouble(),

      top.toDouble(),

      cropWidth.toDouble(),

      cropHeight.toDouble(),
    );
  }


  // ==========================================
  // VALIDATE MODEL INPUT
  // ==========================================

  void _validateInput(
      List<List<List<List<double>>>> input,
      ) {

    if (input.length != 1) {

      throw Exception('Invalid input batch size');
    }

    if (input[0].length !=
        AntiSpoofingConfig.inputChannels) {

      throw Exception('Invalid input channel count');
    }

    for (final channel in input[0]) {

      if (channel.length !=
          AntiSpoofingConfig.inputHeight) {

        throw Exception('Invalid input height');
      }

      for (final row in channel) {

        if (row.length !=
            AntiSpoofingConfig.inputWidth) {

          throw Exception('Invalid input width');
        }

        for (final value in row) {

          if (!value.isFinite ||
              value < 0 ||
              value > 255) {

            throw Exception('Invalid pixel value');
          }
        }
      }
    }
  }
}
