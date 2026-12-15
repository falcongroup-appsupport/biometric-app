import 'package:falcon_biometrics/features/attendance/models/daily_attendance_summary.dart';

class AttendanceResponse {
  final int id;
  final String requestId;

  final int employeeId;
  final String employeeCode;
  final String employeeName;

  final int companyId;
  final String companyName;

  final int departmentId;
  final String departmentName;

  final String attendanceType;
  final String attendanceSource;
  final String recordStatus;

  final String attendanceDate;
  final DateTime attendanceTime;

  final int recordedBy;
  final String recordedByName;

  final String? deviceId;
  final String? deviceName;

  final double? latitude;
  final double? longitude;
  final double? gpsAccuracy;

  final String? locationAddress;

  final double? faceSimilarity;
  final double? faceSimilarityMargin;

  final String? matchedPose;
  final DailyAttendanceSummary? dailySummary;
  final DateTime createdAt;

  const AttendanceResponse({
    required this.id,
    required this.requestId,
    required this.employeeId,
    required this.employeeCode,
    required this.employeeName,
    required this.companyId,
    required this.companyName,
    required this.departmentId,
    required this.departmentName,
    required this.attendanceType,
    required this.attendanceSource,
    required this.recordStatus,
    required this.attendanceDate,
    required this.attendanceTime,
    required this.recordedBy,
    required this.recordedByName,
    this.deviceId,
    this.deviceName,
    this.latitude,
    this.longitude,
    this.gpsAccuracy,
    this.locationAddress,
    this.faceSimilarity,
    this.faceSimilarityMargin,
    this.matchedPose,
    this.dailySummary,
    required this.createdAt,
  });

  factory AttendanceResponse.fromJson(
      Map<String, dynamic> json,
      ) {
    return AttendanceResponse(
      id: json['id'] as int,
      requestId: json['requestId'] as String,

      employeeId: json['employeeId'] as int,
      employeeCode: json['employeeCode'] as String,
      employeeName: json['employeeName'] as String,

      companyId: json['companyId'] as int,
      companyName: json['companyName'] as String,

      departmentId: json['departmentId'] as int,
      departmentName: json['departmentName'] as String,

      attendanceType: json['attendanceType'] as String,
      attendanceSource: json['attendanceSource'] as String,
      recordStatus: json['recordStatus'] as String,

      attendanceDate: json['attendanceDate'] as String,

      attendanceTime: DateTime.parse(
        json['attendanceTime'] as String,
      ),

      recordedBy: json['recordedBy'] as int,
      recordedByName: json['recordedByName'] as String,

      deviceId: json['deviceId'] as String?,
      deviceName: json['deviceName'] as String?,

      latitude: (json['latitude'] as num?)?.toDouble(),

      longitude: (json['longitude'] as num?)?.toDouble(),

      gpsAccuracy:
      (json['gpsAccuracy'] as num?)?.toDouble(),

      locationAddress: json['locationAddress'] as String?,

      faceSimilarity:
      (json['faceSimilarity'] as num?)?.toDouble(),

      faceSimilarityMargin:
      (json['faceSimilarityMargin'] as num?)?.toDouble(),

      matchedPose: json['matchedPose'] as String?,
      dailySummary: json['dailySummary'] == null
          ? null
          : DailyAttendanceSummary.fromJson(
        Map<String, dynamic>.from(
          json['dailySummary'] as Map,
        ),
      ),
      createdAt: DateTime.parse(
        json['createdAt'] as String,
      ),
    );
  }

  bool get isCheckIn =>
      attendanceType == 'CHECK_IN';

  bool get isCheckOut =>
      attendanceType == 'CHECK_OUT';

  bool get isValid =>
      recordStatus == 'VALID';

  String get attendanceLabel =>
      isCheckIn ? 'Check-In' : 'Check-Out';

  String get similarityPercentage =>
      faceSimilarity == null
          ? 'N/A'
          : '${(faceSimilarity! * 100).toStringAsFixed(1)}%';

  String get accuracyLabel =>
      gpsAccuracy == null
          ? 'N/A'
          : '${gpsAccuracy!.toStringAsFixed(1)} m';

  DateTime get localAttendanceTime =>
      attendanceTime.toLocal();
}