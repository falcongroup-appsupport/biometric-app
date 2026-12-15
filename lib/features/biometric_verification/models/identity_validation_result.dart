class IdentityValidationResult {
  final bool isValid;

  final double? similarity;

  final String message;

  final DateTime checkedAt;

  const IdentityValidationResult({
    required this.isValid,
    this.similarity,
    required this.message,
    required this.checkedAt,
  });
}