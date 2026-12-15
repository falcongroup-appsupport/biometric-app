import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../../../core/config/attendance_image_config.dart';

import '../models/attendance_image_result.dart';

class AttendanceImageService {
  const AttendanceImageService();

  // ==========================================
  // PREPARE FULL ATTENDANCE IMAGE
  // ==========================================

  Future<AttendanceImageResult> prepareImage({
    required img.Image sourceImage,
    required Rect faceBoundingBox,
    required DateTime capturedAt,
  }) async {
    final stopwatch = Stopwatch()..start();

    // Use the complete camera frame.
    // No face cropping.

    final result = await compute(
      _compressAttendanceImage,
      sourceImage,
    );

    stopwatch.stop();

    final attendanceImage = AttendanceImageResult(
      bytes: result['bytes'] as Uint8List,
      width: result['width'] as int,
      height: result['height'] as int,
      quality: result['quality'] as int,
      capturedAt: capturedAt.toUtc(),
      processingTimeMs: stopwatch.elapsedMilliseconds,
    );

    debugPrint(
      'Attendance image: '
          '${attendanceImage.width}x${attendanceImage.height}, '
          '${attendanceImage.sizeKB.toStringAsFixed(2)} KB, '
          'quality=${attendanceImage.quality}, '
          '${attendanceImage.processingTimeMs} ms',
    );

    return attendanceImage;
  }
}

// ==========================================
// BACKGROUND IMAGE COMPRESSION
// ==========================================

Map<String, Object> _compressAttendanceImage(
    img.Image source,
    ) {

  // Correct the reversed horizontal orientation.
  // Copy the image to avoid modifying recognition data.

  final correctedImage = img.flipHorizontal(
    img.Image.from(source),
  );

  final int originalWidth = correctedImage.width;
  final int originalHeight = correctedImage.height;

  final int longestSide = math.max(
    originalWidth,
    originalHeight,
  );

  int resolution = math.min(
    longestSide,
    math.min(
      AttendanceImageConfig.imageWidth,
      AttendanceImageConfig.imageHeight,
    ),
  );

  while (true) {

    // Preserve original camera aspect ratio.

    final double scale = resolution / longestSide;

    final int targetWidth = math.max(
      1,
      (originalWidth * scale).round(),
    );

    final int targetHeight = math.max(
      1,
      (originalHeight * scale).round(),
    );

    final resizedImage = img.copyResize(
      correctedImage,
      width: targetWidth,
      height: targetHeight,
      interpolation: img.Interpolation.linear,
    );

    int quality =
        AttendanceImageConfig.initialQuality;

    while (true) {

      final Uint8List jpegBytes = img.encodeJpg(
        resizedImage,
        quality: quality,
      );

      if (jpegBytes.lengthInBytes <=
          AttendanceImageConfig.maxImageSizeBytes) {

        return {
          'bytes': jpegBytes,
          'width': resizedImage.width,
          'height': resizedImage.height,
          'quality': quality,
        };
      }

      if (quality <=
          AttendanceImageConfig.minimumQuality) {
        break;
      }

      quality = math.max(
        AttendanceImageConfig.minimumQuality,
        quality -
            AttendanceImageConfig.qualityReductionStep,
      );
    }

    // Reduce resolution if JPEG compression
    // cannot achieve the required file size.

    if (resolution <=
        AttendanceImageConfig.minimumResolution) {
      break;
    }

    resolution = math.max(
      AttendanceImageConfig.minimumResolution,
      (
          resolution *
              AttendanceImageConfig.resolutionReductionFactor
      ).floor(),
    );
  }

  throw Exception(
    'Unable to compress attendance image within '
        '${AttendanceImageConfig.maxImageSizeKB} KB',
  );
}