import 'attendance_timeline.dart';

class DailyAttendanceSummary {

  final int employeeId;
  final String attendanceDate;

  final DateTime? firstCheckIn;
  final DateTime? lastCheckOut;

  final int totalWorkingSeconds;
  final int totalBreakSeconds;
  final int totalElapsedSeconds;

  final String totalWorkingHours;
  final String totalBreakHours;
  final String totalElapsedHours;

  final int totalCheckIns;
  final int totalCheckOuts;

  final bool currentlyCheckedIn;
  final bool incompleteAttendance;

  final List<AttendanceTimeline> timeline;

  const DailyAttendanceSummary({
    required this.employeeId,
    required this.attendanceDate,
    required this.firstCheckIn,
    required this.lastCheckOut,
    required this.totalWorkingSeconds,
    required this.totalBreakSeconds,
    required this.totalElapsedSeconds,
    required this.totalWorkingHours,
    required this.totalBreakHours,
    required this.totalElapsedHours,
    required this.totalCheckIns,
    required this.totalCheckOuts,
    required this.currentlyCheckedIn,
    required this.incompleteAttendance,
    required this.timeline,
  });

  factory DailyAttendanceSummary.fromJson(
      Map<String, dynamic> json,
      ) {
    return DailyAttendanceSummary(

      employeeId:
      (json['employeeId'] as num).toInt(),

      attendanceDate:
      json['attendanceDate'] as String,

      firstCheckIn:
      json['firstCheckIn'] == null
          ? null
          : DateTime.parse(json['firstCheckIn']),

      lastCheckOut:
      json['lastCheckOut'] == null
          ? null
          : DateTime.parse(json['lastCheckOut']),

      totalWorkingSeconds:
      (json['totalWorkingSeconds'] as num).toInt(),

      totalBreakSeconds:
      (json['totalBreakSeconds'] as num).toInt(),

      totalElapsedSeconds:
      (json['totalElapsedSeconds'] as num).toInt(),

      totalWorkingHours:
      json['totalWorkingHours'] as String,

      totalBreakHours:
      json['totalBreakHours'] as String,

      totalElapsedHours:
      json['totalElapsedHours'] as String,

      totalCheckIns:
      (json['totalCheckIns'] as num).toInt(),

      totalCheckOuts:
      (json['totalCheckOuts'] as num).toInt(),

      currentlyCheckedIn:
      json['currentlyCheckedIn'] == true,

      incompleteAttendance:
      json['incompleteAttendance'] == true,

      timeline: List.unmodifiable(
        (json['timeline'] as List).map(
              (item) => AttendanceTimeline.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        ),
      ),
    );
  }
}