import '../../attendance/models/attendance_image_result.dart';
import '../../face_recognition/models/central_recognition_result.dart';

import '../enums/verification_stage.dart';

class BiometricVerificationResult {

  final bool isVerified;

  final bool attendanceMode;

  final bool passiveLivenessPassed;

  final bool activeLivenessPassed;

  final bool finalPassiveLivenessPassed;

  final bool faceContinuityPassed;

  final double? initialLiveScore;

  final double? finalLiveScore;

  final double? faceContinuitySimilarity;

  final CentralRecognitionResult? recognitionResult;

  final VerificationStage stage;

  final String message;

  final int processingTimeMs;

  final List<double>? verifiedEmbedding;

  final DateTime completedAt;
  final AttendanceImageResult? attendanceImage;

  const BiometricVerificationResult({

    required this.isVerified,

    this.attendanceMode = false,

    required this.passiveLivenessPassed,

    required this.activeLivenessPassed,

    required this.finalPassiveLivenessPassed,

    required this.faceContinuityPassed,

    this.initialLiveScore,

    this.finalLiveScore,

    this.faceContinuitySimilarity,

    this.recognitionResult,

    required this.stage,

    required this.message,

    required this.processingTimeMs,

    this.verifiedEmbedding,

    required this.completedAt,
    this.attendanceImage,
  });

  // ==========================================
  // ALL LIVENESS CHECKS PASSED
  // ==========================================

  bool get isLiveFaceVerified =>

      isVerified &&

          passiveLivenessPassed &&

          (attendanceMode || activeLivenessPassed) &&

          finalPassiveLivenessPassed &&

          faceContinuityPassed;

  // ==========================================
  // EMPLOYEE IDENTIFIED
  // ==========================================

  bool get isEmployeeIdentified =>

      recognitionResult?.recognized == true &&

          recognitionResult?.employeeId != null;

  // ==========================================
  // READY FOR ATTENDANCE SUBMISSION
  // ==========================================

  bool get isReadyForAttendance {

    final embedding = verifiedEmbedding;

    return attendanceMode &&

        isLiveFaceVerified &&

        embedding != null &&

        embedding.length == 128 &&

        embedding.every(
              (value) => value.isFinite,
        );
  }
}