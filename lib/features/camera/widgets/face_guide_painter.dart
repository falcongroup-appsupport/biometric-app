import 'package:flutter/material.dart';

class FaceGuidePainter extends CustomPainter {
  final bool isFaceDetected;

  const FaceGuidePainter({
    this.isFaceDetected = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final oval = Rect.fromCenter(
      center: Offset(
        size.width / 2,
        size.height / 2,
      ),
      width: size.width * 0.72,
      height: size.height * 0.80,
    );

    final backgroundPath = Path()
      ..addRect(
        Rect.fromLTWH(
          0,
          0,
          size.width,
          size.height,
        ),
      );

    final ovalPath = Path()..addOval(oval);

    final overlayPath = Path.combine(
      PathOperation.difference,
      backgroundPath,
      ovalPath,
    );

    final overlayPaint = Paint()
      ..color = Colors.black38;

    canvas.drawPath(
      overlayPath,
      overlayPaint,
    );

    final borderPaint = Paint()
      ..color = isFaceDetected
          ? Colors.greenAccent
          : Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;

    canvas.drawOval(
      oval,
      borderPaint,
    );
  }

  @override
  bool shouldRepaint(
      covariant FaceGuidePainter oldDelegate,
      ) {
    return oldDelegate.isFaceDetected != isFaceDetected;
  }
}