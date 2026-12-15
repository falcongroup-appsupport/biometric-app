import 'package:flutter/material.dart';

import '../models/daily_attendance_summary.dart';

class AttendanceTimelineWidget extends StatelessWidget {

  final DailyAttendanceSummary summary;

  const AttendanceTimelineWidget({
    super.key,
    required this.summary,
  });

  static const Color workingColor = Color(0xFF15803D);

  static const Color breakColor = Color(0xFFF59E0B);

  String _formatTime(DateTime? time) {

    if (time == null) return '--';

    final dubaiTime = time.toUtc().add(
      const Duration(hours: 4),
    );

    final hour = dubaiTime.hour % 12 == 0
        ? 12
        : dubaiTime.hour % 12;

    final minute =
    dubaiTime.minute.toString().padLeft(2, '0');

    final period =
    dubaiTime.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {

    final segments = summary.timeline
        .where((item) => item.durationSeconds > 0)
        .toList();

    return Column(

      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [

        Row(
          children: [

            Expanded(
              child: _buildTime(
                'First Check-In',
                _formatTime(summary.firstCheckIn),
                workingColor,
              ),
            ),

            Expanded(
              child: _buildTime(
                'Last Check-Out',
                _formatTime(summary.lastCheckOut),
                Colors.blue,
              ),
            ),
          ],
        ),

        const SizedBox(height: 24),

        const Text(
          'Total Working Hours',
          textAlign: TextAlign.center,
        ),

        Text(
          summary.totalWorkingHours,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.bold,
            color: workingColor,
          ),
        ),

        const SizedBox(height: 24),

        if (segments.isNotEmpty)

          ClipRRect(
            borderRadius: BorderRadius.circular(6),

            child: SizedBox(
              height: 20,

              child: Row(
                children: segments.map((segment) {

                  return Expanded(

                    flex: segment.durationSeconds,

                    child: Container(
                      color: segment.isWorking
                          ? workingColor
                          : breakColor,
                    ),
                  );

                }).toList(),
              ),
            ),
          ),

        const SizedBox(height: 8),

        Row(
          mainAxisAlignment:
          MainAxisAlignment.spaceBetween,

          children: [
            Text(_formatTime(summary.firstCheckIn)),
            Text(_formatTime(summary.lastCheckOut)),
          ],
        ),

        const SizedBox(height: 20),

        _buildLegend(
          'Working duration',
          summary.totalWorkingHours,
          workingColor,
        ),

        const SizedBox(height: 10),

        _buildLegend(
          'Break duration',
          summary.totalBreakHours,
          breakColor,
        ),

        const Divider(height: 24),

        Row(
          mainAxisAlignment:
          MainAxisAlignment.spaceBetween,

          children: [

            const Text('Total elapsed time'),

            Text(
              summary.totalElapsedHours,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // INDIVIDUAL ATTENDANCE PERIODS

        ...segments.map((segment) {

          final color = segment.isWorking
              ? workingColor
              : breakColor;

          return Padding(

            padding: const EdgeInsets.only(bottom: 10),

            child: Row(

              children: [

                Container(
                  width: 4,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Column(

                    crossAxisAlignment:
                    CrossAxisAlignment.start,

                    children: [

                      Text(
                        segment.isWorking
                            ? 'Checked In'
                            : 'Checked Out',
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      Text(
                        '${_formatTime(segment.startTime)}'
                            ' - '
                            '${_formatTime(segment.endTime)}',
                      ),
                    ],
                  ),
                ),

                Text(segment.formattedDuration),
              ],
            ),
          );
        }),

        if (summary.incompleteAttendance)

          const Text(
            'Attendance requires HR verification.',
            style: TextStyle(color: Colors.orange),
            textAlign: TextAlign.center,
          ),
      ],
    );
  }

  Widget _buildTime(
      String label,
      String value,
      Color color,
      ) {

    return Column(
      children: [

        Text(label),

        const SizedBox(height: 6),

        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildLegend(
      String label,
      String value,
      Color color,
      ) {

    return Row(
      children: [

        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),

        const SizedBox(width: 10),

        Expanded(child: Text(label)),

        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}