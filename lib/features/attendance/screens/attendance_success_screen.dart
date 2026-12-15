import 'package:flutter/material.dart';

import '../models/attendance_response.dart';

import '../widgets/attendance_timeline_widget.dart';

class AttendanceSuccessScreen extends StatelessWidget {

  final AttendanceResponse attendance;
  final VoidCallback? onDone;
  const AttendanceSuccessScreen({
    super.key,
    required this.attendance,
    this.onDone,
  });

  String _formatTime(DateTime time) {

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

    final isCheckIn =
        attendance.attendanceType == 'CHECK_IN';

    return Scaffold(

      backgroundColor: Colors.white,

      body: SafeArea(

        child: Column(

          children: [

            Expanded(

              child: SingleChildScrollView(

                padding: const EdgeInsets.all(24),

                child: Column(

                  crossAxisAlignment:
                  CrossAxisAlignment.stretch,

                  children: [

                    const SizedBox(height: 30),

                    const Icon(
                      Icons.check_circle,
                      size: 90,
                      color: Color(0xFF15803D),
                    ),

                    const SizedBox(height: 20),

                    Text(
                      isCheckIn
                          ? 'Check-In Successful'
                          : 'Check-Out Successful',

                      textAlign: TextAlign.center,

                      style: const TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF15803D),
                      ),
                    ),

                    const SizedBox(height: 16),

                    Text(
                      attendance.employeeName,

                      textAlign: TextAlign.center,

                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    Text(
                      attendance.employeeCode,

                      textAlign: TextAlign.center,

                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 15,
                      ),
                    ),

                    const SizedBox(height: 16),

                    Text(
                      _formatTime(
                        attendance.attendanceTime,
                      ),

                      textAlign: TextAlign.center,

                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    Text(
                      attendance.attendanceDate,
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 24),

                    if (!isCheckIn &&
                        attendance.dailySummary != null) ...[

                      const Divider(),

                      const SizedBox(height: 16),

                      AttendanceTimelineWidget(
                        summary: attendance.dailySummary!,
                      ),

                    ] else if (!isCheckIn)

                      const Text(
                        'Attendance recorded. '
                            'Daily summary is unavailable.',
                        textAlign: TextAlign.center,
                      ),
                  ],
                ),
              ),
            ),

            Padding(

              padding: const EdgeInsets.all(20),

              child: SizedBox(

                width: double.infinity,
                height: 54,

                child: FilledButton(

                  onPressed: () {
                    if (onDone != null) {
                      onDone!();
                    } else {
                      Navigator.pop(context);
                    }
                  },

                  style: FilledButton.styleFrom(
                    backgroundColor:
                    const Color(0xFF0F172A),
                  ),

                  child: const Text('DONE'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}