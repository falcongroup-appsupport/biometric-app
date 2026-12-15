
import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class CameraFrameConverter {

  bool _layoutLogged = false;

  // ==========================================
  // CONVERT CAMERA FRAME
  // ==========================================

  img.Image convert({
    required CameraImage image,
    required InputImageRotation rotation,
  }) {

    if (image.width <= 0 ||
        image.height <= 0) {
      throw StateError(
        'Invalid camera image dimensions',
      );
    }

    if (!_layoutLogged) {
      _logImageLayout(image);
      _layoutLogged = true;
    }

    late final img.Image rgbImage;

    switch (image.format.group) {

      case ImageFormatGroup.nv21:

        rgbImage = _convertNV21(image);
        break;

      case ImageFormatGroup.yuv420:

        rgbImage = _convertYUV420(image);
        break;

      case ImageFormatGroup.bgra8888:

        rgbImage = _convertBGRA8888(image);
        break;

      default:

        throw StateError(
          'Unsupported camera image format: '
              '${image.format.group}',
        );
    }

    return _rotateImage(
      rgbImage,
      rotation,
    );
  }

  // ==========================================
  // ANDROID NV21 TO RGB
  // ==========================================

  img.Image _convertNV21(
      CameraImage image,
      ) {

    final width = image.width;
    final height = image.height;

    if (width.isOdd || height.isOdd) {
      throw StateError(
        'Invalid NV21 image dimensions',
      );
    }

    if (image.planes.length != 1) {
      throw StateError(
        'NV21 requires one image plane',
      );
    }

    final plane = image.planes.first;
    final bytes = plane.bytes;

    final expectedLength =
        width * height * 3 ~/ 2;

    late final int yStride;
    late final int uvStride;
    late final int uvOffset;

    // ==========================================
    // TIGHTLY PACKED NV21
    // ==========================================

    if (bytes.length == expectedLength) {

      yStride = width;
      uvStride = width;
      uvOffset = width * height;

    } else {

      // ========================================
      // PADDED NV21
      // ========================================

      final stride = plane.bytesPerRow;

      if (stride < width ||
          stride.isOdd) {

        throw StateError(
          'Invalid NV21 row stride: $stride',
        );
      }

      final paddedLength =
          stride * height +
              stride * (height ~/ 2);

      if (bytes.length != paddedLength) {

        throw StateError(
          'Unsupported NV21 layout. '
              'Width: $width, '
              'Height: $height, '
              'Stride: $stride, '
              'Actual bytes: ${bytes.length}, '
              'Packed bytes: $expectedLength, '
              'Padded bytes: $paddedLength',
        );
      }

      yStride = stride;
      uvStride = stride;
      uvOffset = stride * height;
    }

    final rgbImage = img.Image(
      width: width,
      height: height,
      numChannels: 3,
    );

    for (int y = 0; y < height; y++) {

      final yRow = y * yStride;

      final uvRow =
          uvOffset +
              (y ~/ 2) * uvStride;

      for (int x = 0; x < width; x++) {

        final yIndex = yRow + x;

        final uvIndex =
            uvRow + (x & ~1);

        final yValue = bytes[yIndex];

        // NV21 stores V followed by U.

        final vValue = bytes[uvIndex];

        final uValue = bytes[uvIndex + 1];

        _writeRgbPixel(
          rgbImage,
          x,
          y,
          yValue,
          uValue,
          vValue,
        );
      }
    }

    return rgbImage;
  }

  // ==========================================
  // ANDROID YUV420 TO RGB
  // ==========================================

  img.Image _convertYUV420(
      CameraImage image,
      ) {

    final width = image.width;
    final height = image.height;

    if (image.planes.length != 3) {

      throw StateError(
        'YUV420 requires three image planes',
      );
    }

    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];

    final yPixelStride =
        yPlane.bytesPerPixel ?? 1;

    final uPixelStride =
        uPlane.bytesPerPixel;

    final vPixelStride =
        vPlane.bytesPerPixel;

    if (uPixelStride == null ||
        vPixelStride == null) {

      throw StateError(
        'Missing YUV420 chroma pixel stride',
      );
    }

    final chromaWidth = (width + 1) ~/ 2;
    final chromaHeight = (height + 1) ~/ 2;

    _validatePlane(
      plane: yPlane,
      width: width,
      height: height,
      pixelStride: yPixelStride,
    );

    _validatePlane(
      plane: uPlane,
      width: chromaWidth,
      height: chromaHeight,
      pixelStride: uPixelStride,
    );

    _validatePlane(
      plane: vPlane,
      width: chromaWidth,
      height: chromaHeight,
      pixelStride: vPixelStride,
    );

    final rgbImage = img.Image(
      width: width,
      height: height,
      numChannels: 3,
    );

    for (int y = 0; y < height; y++) {

      final yRow =
          y * yPlane.bytesPerRow;

      final uRow =
          (y ~/ 2) * uPlane.bytesPerRow;

      final vRow =
          (y ~/ 2) * vPlane.bytesPerRow;

      for (int x = 0; x < width; x++) {

        final yIndex =
            yRow + x * yPixelStride;

        final uIndex =
            uRow +
                (x ~/ 2) * uPixelStride;

        final vIndex =
            vRow +
                (x ~/ 2) * vPixelStride;

        _writeRgbPixel(
          rgbImage,
          x,
          y,
          yPlane.bytes[yIndex],
          uPlane.bytes[uIndex],
          vPlane.bytes[vIndex],
        );
      }
    }

    return rgbImage;
  }

  // ==========================================
  // VALIDATE IMAGE PLANE
  // ==========================================

  void _validatePlane({
    required Plane plane,
    required int width,
    required int height,
    required int pixelStride,
  }) {

    if (pixelStride <= 0 ||
        plane.bytesPerRow <= 0) {

      throw StateError(
        'Invalid camera plane stride',
      );
    }

    final minimumRowLength =
        (width - 1) * pixelStride + 1;

    if (plane.bytesPerRow <
        minimumRowLength) {

      throw StateError(
        'Invalid camera plane row length',
      );
    }

    final requiredLength =
        (height - 1) * plane.bytesPerRow +
            minimumRowLength;

    if (plane.bytes.length <
        requiredLength) {

      throw StateError(
        'Invalid camera plane buffer length',
      );
    }
  }

  // ==========================================
  // YUV PIXEL TO RGB
  // ==========================================

  void _writeRgbPixel(
      img.Image image,
      int x,
      int y,
      int yValue,
      int uValue,
      int vValue,
      ) {

    final c = yValue - 16;
    final d = uValue - 128;
    final e = vValue - 128;

    final r = (
        (298 * c + 409 * e + 128) >> 8
    ).clamp(0, 255).toInt();

    final g = (
        (298 * c -
            100 * d -
            208 * e +
            128) >> 8
    ).clamp(0, 255).toInt();

    final b = (
        (298 * c + 516 * d + 128) >> 8
    ).clamp(0, 255).toInt();

    image.setPixelRgb(
      x,
      y,
      r,
      g,
      b,
    );
  }

  // ==========================================
  // IOS BGRA8888 TO RGB
  // ==========================================

  img.Image _convertBGRA8888(
      CameraImage image,
      ) {

    final width = image.width;
    final height = image.height;

    if (image.planes.length != 1) {

      throw StateError(
        'BGRA8888 requires one image plane',
      );
    }

    final plane = image.planes.first;

    final bytes = plane.bytes;

    final bytesPerRow = plane.bytesPerRow;

    final requiredLength =
        (height - 1) * bytesPerRow +
            width * 4;

    if (bytesPerRow < width * 4 ||
        bytes.length < requiredLength) {

      throw StateError(
        'Invalid BGRA8888 buffer',
      );
    }

    final rgbImage = img.Image(
      width: width,
      height: height,
      numChannels: 3,
    );

    for (int y = 0; y < height; y++) {

      for (int x = 0; x < width; x++) {

        final index =
            y * bytesPerRow + x * 4;

        final b = bytes[index];

        final g = bytes[index + 1];

        final r = bytes[index + 2];

        rgbImage.setPixelRgb(
          x,
          y,
          r,
          g,
          b,
        );
      }
    }

    return rgbImage;
  }

  // ==========================================
  // CORRECT IMAGE ORIENTATION
  // ==========================================

  img.Image _rotateImage(
      img.Image image,
      InputImageRotation rotation,
      ) {

    switch (rotation) {

      case InputImageRotation.rotation0deg:

        return image;

      case InputImageRotation.rotation90deg:

        return img.copyRotate(
          image,
          angle: 90,
        );

      case InputImageRotation.rotation180deg:

        return img.copyRotate(
          image,
          angle: 180,
        );

      case InputImageRotation.rotation270deg:

        return img.copyRotate(
          image,
          angle: 270,
        );
    }
  }

  // ==========================================
  // CAMERA BUFFER DEBUGGING
  // ==========================================

  void _logImageLayout(
      CameraImage image,
      ) {

    print(
      '========== CAMERA FRAME DEBUG ==========',
    );

    print('Width: ${image.width}');
    print('Height: ${image.height}');

    print('Format: ${image.format.group}');
    print('Raw format: ${image.format.raw}');

    print('Plane count: ${image.planes.length}');

    for (int i = 0; i < image.planes.length; i++) {

      final plane = image.planes[i];

      print('Plane $i:');

      print(
        'Bytes length: ${plane.bytes.length}',
      );

      print(
        'Bytes per row: ${plane.bytesPerRow}',
      );

      print(
        'Bytes per pixel: ${plane.bytesPerPixel}',
      );
    }

    print(
      'Expected NV21 size: '
          '${image.width * image.height * 3 ~/ 2}',
    );

    print(
      '========================================',
    );
  }
}
