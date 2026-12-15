
class CentralRecognitionResult {

  final bool recognized;

  final int? employeeId;

  final String? employeeCode;

  final String? fullName;

  final String? companyName;

  final String? departmentName;

  final String? matchedPose;

  final double? similarity;

  final double? similarityMargin;

  final int processingTimeMs;

  final String message;

  const CentralRecognitionResult({

    required this.recognized,

    this.employeeId,

    this.employeeCode,

    this.fullName,

    this.companyName,

    this.departmentName,

    this.matchedPose,

    this.similarity,

    this.similarityMargin,

    required this.processingTimeMs,

    required this.message,
  });

  // ==========================================
  // SIMILARITY SCORE
  // ==========================================

  String get similarityDisplay {

    if (similarity == null) {
      return 'N/A';
    }

    return similarity!.toStringAsFixed(4);
  }

  // ==========================================
  // JSON RESPONSE
  // ==========================================

  factory CentralRecognitionResult.fromJson(
      Map<String, dynamic> json,
      ) {

    return CentralRecognitionResult(

      recognized:
      json['recognized'] as bool,

      employeeId:
      json['employeeId'] as int?,

      employeeCode:
      json['employeeCode'] as String?,

      fullName:
      json['fullName'] as String?,

      companyName:
      json['companyName'] as String?,

      departmentName:
      json['departmentName'] as String?,

      matchedPose:
      json['matchedPose'] as String?,

      similarity:
      (json['similarity'] as num?)?.toDouble(),

      similarityMargin:
      (json['similarityMargin'] as num?)?.toDouble(),

      processingTimeMs:
      json['processingTimeMs'] as int,

      message:
      json['message'] as String,
    );
  }
}
