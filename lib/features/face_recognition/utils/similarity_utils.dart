
import 'dart:math';

class SimilarityUtils {
  static double cosineSimilarity(
      List<double> first,
      List<double> second,
      ) {
    if (first.isEmpty ||
        first.length != second.length) {
      throw ArgumentError(
        'Embedding dimensions do not match',
      );
    }

    double dotProduct = 0.0;

    double firstMagnitude = 0.0;

    double secondMagnitude = 0.0;

    for (int i = 0; i < first.length; i++) {
      final a = first[i];

      final b = second[i];

      if (!a.isFinite || !b.isFinite) {
        throw ArgumentError(
          'Invalid embedding values',
        );
      }

      dotProduct += a * b;

      firstMagnitude += a * a;

      secondMagnitude += b * b;
    }

    if (firstMagnitude <= 0 ||
        secondMagnitude <= 0) {
      throw ArgumentError(
        'Invalid embedding magnitude',
      );
    }

    final similarity = dotProduct /
        (
            sqrt(firstMagnitude) *
                sqrt(secondMagnitude)
        );

    return similarity
        .clamp(-1.0, 1.0)
        .toDouble();
  }
}
