import 'attendance_image_result.dart';

class AttendanceRequest {
  final AttendanceImageResult? attendanceImage;
  final String requestId;
  final String attendanceType;
  final String modelVersion;
  final List<double> embedding;
  final Map<String, dynamic> location;
  final String? deviceId;
  final String? deviceName;

  const AttendanceRequest({
    required this.requestId,
    required this.attendanceType,
    required this.modelVersion,
    required this.embedding,
    required this.location,
    this.deviceId,
    this.deviceName,
    this.attendanceImage,
  });

  Map<String, dynamic> toJson() {
    return {
      'requestId': requestId,
      'attendanceType': attendanceType,
      'modelVersion': modelVersion,
      'embedding': embedding,
      'location': location,
      'deviceId': deviceId,
      'deviceName': deviceName,
    };
  }
}