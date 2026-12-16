import 'dart:typed_data';
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'dart:io';
import 'camera_frame_converter.dart';

/// Detector and biometric models share the same upright pixel coordinates.
class NormalizedCameraFrame {
  final img.Image image;
  final InputImage input;
  final int rotation;
  NormalizedCameraFrame(this.image, this.input, this.rotation);
}

class NormalizedCameraFrameService {
  final _converter = CameraFrameConverter();
  NormalizedCameraFrame convert(CameraImage frame, CameraController controller) {
    const orientations = {DeviceOrientation.portraitUp: 0,
      DeviceOrientation.landscapeLeft: 90, DeviceOrientation.portraitDown: 180,
      DeviceOrientation.landscapeRight: 270};
    final sensor = controller.description.sensorOrientation;
    final device = orientations[controller.value.deviceOrientation]!;
    final degrees = Platform.isIOS
        ? 0
        : (sensor +
        (controller.description.lensDirection ==
            CameraLensDirection.front
            ? device
            : -device) +
        360) %
        360;
    final rotation = InputImageRotationValue.fromRawValue(degrees);
    if (rotation == null) throw StateError('Unsupported sensor rotation: $degrees');
    print(
      'Camera platform: ${Platform.operatingSystem}, '
          'frame: ${frame.width}x${frame.height}, '
          'format: ${frame.format.group}, '
          'sensor: $sensor, '
          'device: $device, '
          'rotation: $degrees',
    );
    final image = _converter.convert(image: frame, rotation: rotation);
    return fromUprightImage(image, degrees);
  }

  NormalizedCameraFrame fromUprightImage(img.Image image, [int degrees = 0]) {
    // NV21 requires even dimensions. Crop at most one edge pixel.
    if (image.width.isOdd || image.height.isOdd) {
      image = img.copyCrop(image, x: 0, y: 0, width: image.width & ~1, height: image.height & ~1);
    }
    final w = image.width, h = image.height;
    final bytes = Uint8List(Platform.isIOS ? w*h*4 : w*h*3~/2);
    int clamp(num v) => v.round().clamp(0,255).toInt();
    for (var y=0; y<h; y++) {
      for (var x=0; x<w; x++) {
        final p = image.getPixel(x,y);
        if (Platform.isIOS) {
          final i=(y*w+x)*4;
          bytes[i]=p.b.toInt(); bytes[i+1]=p.g.toInt(); bytes[i+2]=p.r.toInt(); bytes[i+3]=255;
        } else {
          bytes[y*w+x]=clamp(16+.257*p.r+.504*p.g+.098*p.b);
          if (x.isEven && y.isEven) {
            double r=0,g=0,b=0;
            for(var dy=0;dy<2;dy++) { for(var dx=0;dx<2;dx++) {
              final q=image.getPixel(x+dx,y+dy); r+=q.r/4; g+=q.g/4; b+=q.b/4;
            }}
            final i=w*h+(y~/2)*w+x;
            bytes[i]=clamp(128+.439*r-.368*g-.071*b);
            bytes[i+1]=clamp(128-.148*r-.291*g+.439*b);
          }
        }
      }
    }
    return NormalizedCameraFrame(image, InputImage.fromBytes(bytes: bytes,
      metadata: InputImageMetadata(size: Size(w.toDouble(),h.toDouble()),
        rotation: InputImageRotation.rotation0deg,
        format: Platform.isIOS ? InputImageFormat.bgra8888 : InputImageFormat.nv21,
        bytesPerRow: Platform.isIOS ? w*4 : w)), degrees);
  }
}
