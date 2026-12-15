
import 'package:flutter/material.dart';

import '../models/liveness_result.dart';

class LivenessProgress extends StatelessWidget {
  final LivenessResult? result;

  final int remainingSeconds;

  const LivenessProgress({
    super.key,
    required this.result,
    required this.remainingSeconds,
  });

  @override
  Widget build(BuildContext context) {
    final completed = result?.completedChallenges ?? 0;

    final total = result?.totalChallenges ?? 2;

    final progress = result?.progress ?? 0.0;

    final isCompleted = result?.isCompleted ?? false;

    final color = isCompleted
        ? Colors.green
        : const Color(0xFF2563EB);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,

          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Challenges: $completed / $total',

                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                Icon(
                  Icons.timer_outlined,
                  color: color,
                ),

                const SizedBox(width: 5),

                Text(
                  '${remainingSeconds}s',

                  style: TextStyle(
                    color: remainingSeconds <= 5
                        ? Colors.red
                        : color,

                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              color: color,

              borderRadius:
              BorderRadius.circular(8),
            ),

            const SizedBox(height: 10),

            Text(
              isCompleted
                  ? 'All challenges completed'
                  : '${(progress * 100).toInt()}% completed',
            ),
          ],
        ),
      ),
    );
  }
}
