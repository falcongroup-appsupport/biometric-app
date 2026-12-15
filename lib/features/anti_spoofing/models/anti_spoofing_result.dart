
class AntiSpoofingResult {

  final bool isLive;

  final double liveScore;

  final double spoofScore;

  final int predictedClass;

  final List<double> scores;

  final int processingTimeMs;

  final String message;

  AntiSpoofingResult({

    required this.isLive,

    required this.liveScore,

    required this.spoofScore,

    required this.predictedClass,

    required List<double> scores,

    required this.processingTimeMs,

    required this.message,

  }) : scores = List.unmodifiable(scores);


  bool get isSpoof => !isLive;


  double get livePercentage =>
      liveScore * 100;


  double get spoofPercentage =>
      spoofScore * 100;


  String get status =>
      isLive ? 'LIVE_CANDIDATE' : 'REJECTED';


  Map<String, dynamic> toJson() {

    return {

      'isLive': isLive,

      'liveScore': liveScore,

      'spoofScore': spoofScore,

      'predictedClass': predictedClass,

      'scores': scores,

      'processingTimeMs': processingTimeMs,

      'message': message,
    };
  }
}
