
import 'liveness_challenge.dart';

enum LivenessStatus {

  waiting,

  inProgress,

  completed,

  failed,

  expired
}

class LivenessResult {

  final LivenessStatus status;

  final LivenessChallenge? currentChallenge;

  final int completedChallenges;

  final int totalChallenges;

  final String message;

  const LivenessResult({

    required this.status,

    this.currentChallenge,

    required this.completedChallenges,

    required this.totalChallenges,

    required this.message,
  });

  bool get isCompleted =>
      status == LivenessStatus.completed;

  bool get isFailed =>
      status == LivenessStatus.failed;

  bool get isExpired =>
      status == LivenessStatus.expired;

  double get progress {

    if (totalChallenges == 0) {
      return 0.0;
    }

    return completedChallenges /
        totalChallenges;
  }
}
