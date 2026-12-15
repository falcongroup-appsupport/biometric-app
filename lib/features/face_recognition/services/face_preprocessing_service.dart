import 'dart:async';
import 'package:flutter/foundation.dart';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:image/image.dart' as img;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../../biometric_verification/services/normalized_camera_frame.dart';

class FacePreprocessingService {

  FaceDetector? _alignmentDetector;

  void dispose() {
    final detector = _alignmentDetector;
    _alignmentDetector = null;
    if (detector != null) {
      unawaited(detector.close().catchError((Object error) {
        debugPrint('Alignment detector close failed: $error');
      }));
    }
  }

  static const int inputWidth = 112;

  static const int inputHeight = 112;

  // ==========================================
  // CROP FACE FROM IMAGE FILE
  // ==========================================

  Future<img.Image> cropFace({
    required String imagePath,
    required Rect boundingBox,
  }) async {

    final bytes =
    await File(imagePath).readAsBytes();

    final decoded = img.decodeImage(bytes);

    if (decoded == null) {
      throw StateError(
        'Unable to decode image',
      );
    }

    final image =
    img.bakeOrientation(decoded);

    return alignFaceFromImage(
      image: image,
      boundingBox: boundingBox,
    );
  }

  // Shared five-point similarity transform for enrollment and recognition.
  Future<img.Image> alignFaceFromImage({required img.Image image,
      required Rect boundingBox, NormalizedCameraFrame? normalizedFrame}) async {
    final frame = normalizedFrame ?? NormalizedCameraFrameService().fromUprightImage(image);
    final detector = _alignmentDetector ??= FaceDetector(options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.accurate, enableLandmarks: true,
      minFaceSize: 0.05));
    {
      final faces = await detector.processImage(frame.input);
      double overlap(Rect a, Rect b) {
        final r = a.intersect(b);
        if (r.isEmpty) return 0;
        final area = r.width * r.height;
        return area / (a.width*a.height + b.width*b.height - area);
      }
      final ranked = faces.toList()..sort((a,b) =>
        overlap(b.boundingBox,boundingBox).compareTo(overlap(a.boundingBox,boundingBox)));
      if (ranked.isEmpty || overlap(ranked.first.boundingBox,boundingBox) < 0.4) {
        throw StateError('Unable to locate the same face for alignment');
      }
      final face = ranked.first;
      Offset point(FaceLandmarkType type) {
        final p = face.landmarks[type]?.position;
        if (p == null) throw StateError('Facial landmarks unavailable');
        return Offset(p.x.toDouble(),p.y.toDouble());
      }
      final eyes = [point(FaceLandmarkType.leftEye),point(FaceLandmarkType.rightEye)]
        ..sort((a,b)=>a.dx.compareTo(b.dx));
      final mouth = [point(FaceLandmarkType.leftMouth),point(FaceLandmarkType.rightMouth)]
        ..sort((a,b)=>a.dx.compareTo(b.dx));
      final source = [eyes[0],eyes[1],point(FaceLandmarkType.noseBase),mouth[0],mouth[1]];
      const target = [Offset(38.2946,51.6963),Offset(73.5318,51.5014),
        Offset(56.0252,71.7366),Offset(41.5493,92.3655),Offset(70.7299,92.2041)];
      // Fit inverse similarity transform: output coordinates -> source pixels.
      final tc = target.reduce((a,b)=>a+b)/5;
      final sc = source.reduce((a,b)=>a+b)/5;
      double den=0, dot=0, cross=0;
      for(var i=0;i<5;i++) {
        final t=target[i]-tc, q=source[i]-sc;
        den+=t.dx*t.dx+t.dy*t.dy;
        dot+=t.dx*q.dx+t.dy*q.dy;
        cross+=t.dx*q.dy-t.dy*q.dx;
      }
      final a=dot/den, b=cross/den;
      if (!a.isFinite || !b.isFinite || a*a+b*b < 0.1) {
        throw StateError('Invalid face alignment');
      }
      final output=img.Image(width:112,height:112,numChannels:3);
      for(var y=0;y<112;y++) { for(var x=0;x<112;x++) {
        final dx=x-tc.dx, dy=y-tc.dy;
        final sx=(sc.dx+a*dx-b*dy).clamp(0.0,frame.image.width-1.0).toDouble();
        final sy=(sc.dy+b*dx+a*dy).clamp(0.0,frame.image.height-1.0).toDouble();
        final pixel=frame.image.getPixelInterpolate(sx,sy,interpolation:img.Interpolation.linear);
        output.setPixelRgb(x,y,pixel.r,pixel.g,pixel.b);
      }}
      return output;
    }
  }

  // ==========================================
  // CROP FACE DIRECTLY FROM MEMORY
  // ==========================================

  img.Image cropFaceFromImage({
    required img.Image image,
    required Rect boundingBox,
  }) {

    if (boundingBox.width <= 0 ||
        boundingBox.height <= 0 ||
        !boundingBox.left.isFinite ||
        !boundingBox.top.isFinite ||
        !boundingBox.right.isFinite ||
        !boundingBox.bottom.isFinite) {

      throw StateError(
        'Invalid face bounding box',
      );
    }

    final imageBounds = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );

    if (!imageBounds.overlaps(boundingBox)) {

      throw StateError(
        'Face bounding box outside image',
      );
    }

    final centerX = boundingBox.center.dx;

    final centerY = boundingBox.center.dy;

    // Preserve existing enrollment crop scale.

    final requestedSize = math.max(
      boundingBox.width,
      boundingBox.height,
    ) * 1.20;

    final size = math.min(
      requestedSize.ceil(),
      math.min(
        image.width,
        image.height,
      ),
    );

    if (size < 70) {

      throw StateError(
        'Face is too small',
      );
    }

    final x = (centerX - size / 2)
        .round()
        .clamp(0, image.width - size)
        .toInt();

    final y = (centerY - size / 2)
        .round()
        .clamp(0, image.height - size)
        .toInt();

    final cropped = img.copyCrop(
      image,
      x: x,
      y: y,
      width: size,
      height: size,
    );

    return img.copyResize(
      cropped,
      width: inputWidth,
      height: inputHeight,
      interpolation:
      img.Interpolation.linear,
    );
  }

  // ==========================================
  // PREPROCESS EXISTING IMAGE FILE
  // ==========================================

  Future<List<List<List<List<double>>>>>
  preprocessFace(
      String faceImagePath,
      ) async {

    final bytes =
    await File(faceImagePath).readAsBytes();

    final decoded = img.decodeImage(bytes);

    if (decoded == null) {

      throw StateError(
        'Unable to decode face',
      );
    }

    final oriented =
    img.bakeOrientation(decoded);

    return imageToTensor(oriented);
  }

  // ==========================================
  // RGB IMAGE TO NCHW TENSOR
  // ==========================================

  List<List<List<List<double>>>> imageToTensor(
      img.Image image,
      ) {

    final resized =
    image.width == inputWidth &&
        image.height == inputHeight
        ? image
        : img.copyResize(
      image,
      width: inputWidth,
      height: inputHeight,
      interpolation:
      img.Interpolation.linear,
    );

    final input = List.generate(
      1,
          (_) => List.generate(
        3,
            (_) => List.generate(
          inputHeight,
              (_) => List<double>.filled(
            inputWidth,
            0.0,
          ),
        ),
      ),
    );

    for (int y = 0; y < inputHeight; y++) {

      for (int x = 0; x < inputWidth; x++) {

        final pixel =
        resized.getPixel(x, y);

        input[0][0][y][x] =
            pixel.rNormalized.toDouble();

        input[0][1][y][x] =
            pixel.gNormalized.toDouble();

        input[0][2][y][x] =
            pixel.bNormalized.toDouble();
      }
    }

    return input;
  }
}