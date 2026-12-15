
class BiometricValidationResult {
  final bool isValid;

  final String message;

  final double? similarity;

  final String? matchedEmployeeCode;

  const BiometricValidationResult({
    required this.isValid,
    required this.message,
    this.similarity,
    this.matchedEmployeeCode,
  });

  factory BiometricValidationResult.success({
    String message = 'Biometric validation passed',
    double? similarity,
  }) {
    return BiometricValidationResult(
      isValid: true,
      message: message,
      similarity: similarity,
    );
  }

  factory BiometricValidationResult.failure({
    required String message,
    double? similarity,
    String? matchedEmployeeCode,
  }) {
    return BiometricValidationResult(
      isValid: false,
      message: message,
      similarity: similarity,
      matchedEmployeeCode: matchedEmployeeCode,
    );
  }
}
