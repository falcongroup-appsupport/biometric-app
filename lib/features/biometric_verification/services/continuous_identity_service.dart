import 'dart:math';

import '../config/verification_config.dart';

import '../models/identity_validation_result.dart';

class ContinuousIdentityService {
  List<double>? _referenceEmbedding;

  final Stopwatch _clock = Stopwatch();

  Duration? _lastSuccessfulCheck;

  int _successfulChecks = 0;

  bool _isActive = false;

  bool _hasFailed = false;

  // ==========================================
  // PUBLIC GETTERS
  // ==========================================

  bool get isActive => _isActive;

  bool get hasFailed => _hasFailed;

  int get successfulChecks => _successfulChecks;

  // ==========================================
  // START IDENTITY SESSION
  // ==========================================

  void startSession(
      List<double> referenceEmbedding,
      ) {
    if (_isActive) {
      throw StateError(
        'Identity session already active',
      );
    }

    if (!_isValidEmbedding(referenceEmbedding)) {
      throw StateError(
        'Invalid reference embedding',
      );
    }

    _referenceEmbedding =
    List<double>.unmodifiable(
      referenceEmbedding,
    );

    _successfulChecks = 0;

    _lastSuccessfulCheck = null;

    _hasFailed = false;

    _isActive = true;

    _clock
      ..reset()
      ..start();
  }

  // ==========================================
  // CHECK IF IDENTITY VALIDATION IS REQUIRED
  // ==========================================

  bool get shouldCheckIdentity {
    if (!_isActive || _hasFailed) {
      return false;
    }

    final lastCheck = _lastSuccessfulCheck;

    if (lastCheck == null) {
      return true;
    }

    return _clock.elapsed - lastCheck >=
        VerificationConfig.identityCheckInterval;
  }

  // ==========================================
  // CHECK IDENTITY FRESHNESS
  // ==========================================

  bool get isIdentityFresh {
    if (!_isActive || _hasFailed) {
      return false;
    }

    final lastCheck = _lastSuccessfulCheck;

    if (lastCheck == null) {
      return false;
    }

    return _clock.elapsed - lastCheck <=
        VerificationConfig.maximumIdentityCheckGap;
  }

  // ==========================================
  // VALIDATE CURRENT FACE
  // ==========================================

  IdentityValidationResult validateIdentity(
      List<double> currentEmbedding,
      ) {
    if (!_isActive || _hasFailed) {
      return _fail(
        'Identity session unavailable',
      );
    }

    final reference = _referenceEmbedding;

    if (reference == null) {
      return _fail(
        'Reference face unavailable',
      );
    }

    if (!_isValidEmbedding(currentEmbedding)) {
      return _fail(
        'Invalid current face embedding',
      );
    }

    final lastCheck =
        _lastSuccessfulCheck ?? Duration.zero;

    if (_clock.elapsed - lastCheck >
        VerificationConfig.maximumIdentityCheckGap) {
      return _fail(
        'Identity verification expired',
      );
    }

    final similarity = _cosineSimilarity(
      reference,
      currentEmbedding,
    );

    if (!similarity.isFinite ||
        similarity <
            VerificationConfig
                .continuousIdentityThreshold) {
      return _fail(
        'Face identity changed during verification',
        similarity: similarity,
      );
    }

    _successfulChecks++;

    _lastSuccessfulCheck = _clock.elapsed;

    return IdentityValidationResult(
      isValid: true,

      similarity: similarity,

      message: 'Face identity confirmed',

      checkedAt: DateTime.now().toUtc(),
    );
  }

  // ==========================================
  // FINAL SESSION VALIDATION
  // ==========================================

  bool get canCompleteSession {
    return _isActive &&
        !_hasFailed &&
        isIdentityFresh &&
        _successfulChecks >=
            VerificationConfig.minimumIdentityChecks;
  }

  // ==========================================
  // VALIDATE EMBEDDING
  // ==========================================

  bool _isValidEmbedding(
      List<double> embedding,
      ) {
    if (embedding.length !=
        VerificationConfig.embeddingSize) {
      return false;
    }

    double squaredNorm = 0;

    for (final value in embedding) {
      if (!value.isFinite ||
          value.abs() > 1.000001) {
        return false;
      }

      squaredNorm += value * value;
    }

    return (squaredNorm - 1.0).abs() <= 0.001;
  }

  // ==========================================
  // COSINE SIMILARITY
  // ==========================================

  double _cosineSimilarity(
      List<double> first,
      List<double> second,
      ) {
    double dotProduct = 0;

    double firstNorm = 0;

    double secondNorm = 0;

    for (int i = 0; i < first.length; i++) {
      dotProduct += first[i] * second[i];

      firstNorm += first[i] * first[i];

      secondNorm += second[i] * second[i];
    }

    final denominator =
        sqrt(firstNorm) * sqrt(secondNorm);

    if (denominator <= 0 ||
        !denominator.isFinite) {
      return double.nan;
    }

    return (dotProduct / denominator)
        .clamp(-1.0, 1.0)
        .toDouble();
  }

  // ==========================================
  // FAIL SESSION
  // ==========================================

  IdentityValidationResult _fail(
      String message, {
        double? similarity,
      }) {
    _hasFailed = true;

    return IdentityValidationResult(
      isValid: false,

      similarity: similarity,

      message: message,

      checkedAt: DateTime.now().toUtc(),
    );
  }

  // ==========================================
  // RESET SESSION
  // ==========================================

  void reset() {
    _clock
      ..stop()
      ..reset();

    _referenceEmbedding = null;

    _lastSuccessfulCheck = null;

    _successfulChecks = 0;

    _isActive = false;

    _hasFailed = false;
  }

  void dispose() {
    reset();
  }
}