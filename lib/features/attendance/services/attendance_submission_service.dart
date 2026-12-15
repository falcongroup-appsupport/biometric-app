import '../../../core/network/api_exception.dart';
import '../../../core/config/attendance_image_config.dart';

import '../../biometric_verification/models/biometric_verification_result.dart';

import '../models/attendance_request.dart';

import '../models/attendance_response.dart';

import 'attendance_service.dart';

class AttendanceSubmissionService {

  final AttendanceService _attendanceService =
      AttendanceService.instance;

  bool _isSubmitting = false;

  bool get isSubmitting => _isSubmitting;

  // ==========================================
  // PREPARE ATTENDANCE REQUEST
  // ==========================================

  AttendanceRequest prepareRequest({

    required BiometricVerificationResult verification,

    required String attendanceType,

    required Map<String, dynamic> location,

    String? deviceId,

    String? deviceName,

  }) {

    if (!verification.isReadyForAttendance) {

      throw ApiException(
        'Live face verification failed. '
            'Please try again.',
      );
    }

    if (attendanceType != 'CHECK_IN' &&
        attendanceType != 'CHECK_OUT') {

      throw ApiException(
        'Invalid attendance operation.',
      );
    }

    final embedding =
    verification.verifiedEmbedding!;

    final squaredNorm = embedding.fold<double>(

      0.0,

          (sum, value) => sum + value * value,
    );

    if ((squaredNorm - 1.0).abs() > 0.002) {

      throw ApiException(
        'Face verification failed. '
            'Please try again.',
      );
    }

    final age = DateTime.now()
        .toUtc()
        .difference(
      verification.completedAt.toUtc(),
    );

    if (age.isNegative ||
        age > const Duration(seconds: 60)) {

      throw ApiException(
        'Face verification expired. '
            'Please try again.',
      );
    }

    if (location.isEmpty) {

      throw ApiException(
        'Location unavailable. '
            'Please enable GPS and try again.',
      );
    }

    if (AttendanceImageConfig.enabled && verification.attendanceImage == null) {
      throw ApiException('Attendance photograph unavailable. Please try again.');
    }

    return AttendanceRequest(
      attendanceImage: verification.attendanceImage,

      requestId:
      _attendanceService.generateRequestId(),

      attendanceType:
      attendanceType,

      modelVersion:
      'qualcomm-mobilefacenet-aligned-v2',

      embedding:
      List<double>.unmodifiable(
        embedding,
      ),

      location:
      Map<String, dynamic>.unmodifiable(
        location,
      ),

      deviceId:
      deviceId,

      deviceName:
      deviceName,
    );
  }

  // ==========================================
  // SUBMIT ATTENDANCE
  // ==========================================

  Future<AttendanceResponse> submit(

      AttendanceRequest request,

      ) async {

    if (_isSubmitting) {

      throw ApiException(
        'Attendance submission already in progress.',
      );
    }

    _isSubmitting = true;

    try {

      return await _attendanceService.recordAttendance(
        request,
      );

    } finally {

      _isSubmitting = false;
    }
  }
}