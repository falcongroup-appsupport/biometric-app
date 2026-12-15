class AttendanceTimeline {

  final String type;
  final DateTime startTime;
  final DateTime endTime;
  final int durationSeconds;

  const AttendanceTimeline({
    required this.type,
    required this.startTime,
    required this.endTime,
    required this.durationSeconds,
  });

  factory AttendanceTimeline.fromJson(
      Map<String, dynamic> json,
      ) {
    return AttendanceTimeline(
      type: json['type'] as String,
      startTime: DateTime.parse(
        json['startTime'] as String,
      ),
      endTime: DateTime.parse(
        json['endTime'] as String,
      ),
      durationSeconds:
      (json['durationSeconds'] as num).toInt(),
    );
  }

  bool get isWorking => type == 'WORKING';

  bool get isBreak => type == 'BREAK';

  String get formattedDuration {
    final hours = durationSeconds ~/ 3600;
    final minutes = (durationSeconds % 3600) ~/ 60;

    return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
  }
}