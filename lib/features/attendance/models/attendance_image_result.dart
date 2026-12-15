import 'dart:typed_data';

class AttendanceImageResult {
  final Uint8List bytes;

  final int width;

  final int height;

  final int quality;

  final DateTime capturedAt;

  final int processingTimeMs;

  const AttendanceImageResult({
    required this.bytes,
    required this.width,
    required this.height,
    required this.quality,
    required this.capturedAt,
    required this.processingTimeMs,
  });

  int get sizeBytes => bytes.lengthInBytes;

  double get sizeKB => sizeBytes / 1024;

  String get contentType => 'image/jpeg';

  String get fileName =>
      'attendance_${capturedAt.millisecondsSinceEpoch}.jpg';
}