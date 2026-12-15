import 'dart:convert';
import 'package:dio/dio.dart';
import '../../../core/config/attendance_image_config.dart';
import 'package:uuid/uuid.dart';

import '../../../core/config/api_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

import '../models/attendance_request.dart';
import '../models/attendance_response.dart';

// ==========================================
// UNCERTAIN ATTENDANCE SUBMISSION
// ==========================================

class AttendanceSubmissionUncertainException
    implements Exception {

  final String message;

  const AttendanceSubmissionUncertainException(
      this.message,
      );

  @override
  String toString() => message;
}

// ==========================================
// ATTENDANCE SERVICE
// ==========================================

class AttendanceService {

  AttendanceService._();

  static final AttendanceService instance =
  AttendanceService._();

  final Dio _dio = ApiClient.instance.dio;

  final Uuid _uuid = const Uuid();

  // ==========================================
  // CREATE UNIQUE REQUEST ID
  // ==========================================

  String generateRequestId() {
    return _uuid.v4();
  }

  // ==========================================
  // RECORD ATTENDANCE
  // ==========================================

  Future<AttendanceResponse> recordAttendance(
      AttendanceRequest request,
      ) async {

    _validateRequest(request);

    try {

      final image = request.attendanceImage;
      if (AttendanceImageConfig.enabled && image == null) {
        throw ApiException('Attendance photograph unavailable. Please try again.');
      }
      if (image != null && (image.sizeBytes <= 0 ||
          image.sizeBytes > AttendanceImageConfig.maxImageSizeBytes ||
          image.width <= 0 || image.height <= 0 ||
          image.width > AttendanceImageConfig.imageWidth ||
          image.height > AttendanceImageConfig.imageHeight)) {
        throw ApiException('Invalid attendance photograph. Please try again.');
      }
      // Build fresh multipart streams on every retry; retain the same request ID,
      // JPEG bytes and original capture timestamp in AttendanceRequest.
      final Object requestData = image == null ? request.toJson() : FormData.fromMap({
        'request': MultipartFile.fromString(
          jsonEncode(request.toJson()),
          contentType: DioMediaType('application', 'json'),
        ),
        'image': MultipartFile.fromBytes(
          image.bytes,
          filename: image.fileName,
          contentType: DioMediaType('image', 'jpeg'),
        ),
        'imageCapturedAt': image.capturedAt.toUtc().toIso8601String(),
      });
      final response = await _dio.post(
        ApiConfig.attendanceRecord,
        data: requestData,
        options: Options(contentType: image == null
            ? Headers.jsonContentType : Headers.multipartFormDataContentType),
      );

      final body = response.data;

      // INVALID SERVER RESPONSE

      if (body is! Map) {

        throw const AttendanceSubmissionUncertainException(
          'Unable to confirm your attendance. '
              'Please retry the same request.',
        );
      }

      // CONFIRMED FAILURE

      if (body['success'] == false) {

        throw ApiException(
          _resolveErrorMessage(
            errorCode: body['errorCode']?.toString(),
            serverMessage: body['message']?.toString(),
            statusCode: response.statusCode,
          ),
        );
      }

      if (body['success'] != true) {

        throw const AttendanceSubmissionUncertainException(
          'Attendance confirmation is unavailable. '
              'Please retry the same request.',
        );
      }

      // SUCCESS RESPONSE

      final responseData = body['data'];

      if (responseData is! Map) {

        throw const AttendanceSubmissionUncertainException(
          'Attendance may have been recorded, '
              'but confirmation is unavailable. '
              'Please retry the same request.',
        );
      }

      try {

        return AttendanceResponse.fromJson(
          Map<String, dynamic>.from(responseData),
        );

      } catch (_) {

        throw const AttendanceSubmissionUncertainException(
          'Attendance confirmation could not be processed. '
              'Please retry the same request or contact the IT Team.',
        );
      }

    } on DioException catch (exception) {

      _handleDioException(exception);
    }
  }

  // ==========================================
  // HANDLE SERVER AND NETWORK ERRORS
  // ==========================================

  Never _handleDioException(
      DioException exception,
      ) {

    final statusCode =
        exception.response?.statusCode;

    final responseData =
        exception.response?.data;

    String? serverMessage;

    String? errorCode;

    if (responseData is Map) {

      serverMessage =
          responseData['message']?.toString();

      errorCode =
          responseData['errorCode']?.toString();
    }

    // SESSION EXPIRED

    if (statusCode == 401) {

      throw ApiException(
        'Your session has expired. Please log in again.',
      );
    }

    // NETWORK OR SERVER FAILURE
    // ATTENDANCE MAY ALREADY BE SAVED

    if (statusCode == null ||
        statusCode >= 500 ||
        statusCode == 408 ||
        exception.type == DioExceptionType.connectionTimeout ||
        exception.type == DioExceptionType.receiveTimeout ||
        exception.type == DioExceptionType.sendTimeout ||
        exception.type == DioExceptionType.connectionError ||
        exception.type == DioExceptionType.cancel) {

      throw const AttendanceSubmissionUncertainException(
        'Unable to confirm your attendance. '
            'Please check your connection and retry '
            'the same request. '
            'If the problem continues, contact the IT Team.',
      );
    }

    // CONFIRMED CLIENT OR BUSINESS ERROR

    throw ApiException(
      _resolveErrorMessage(
        errorCode: errorCode,
        serverMessage: serverMessage,
        statusCode: statusCode,
      ),
    );
  }

  // ==========================================
  // EMPLOYEE FRIENDLY ERROR MESSAGES
  // ==========================================

  String _resolveErrorMessage({

    String? errorCode,

    String? serverMessage,

    int? statusCode,

  }) {

    final message = serverMessage?.trim();

    // PRESERVE TRUSTED BUSINESS MESSAGES
    // INCLUDING ACTUAL ATTENDANCE TIMESTAMPS

    if (_knownErrorCodes.contains(errorCode) &&
        message != null &&
        message.isNotEmpty) {

      return message;
    }

    switch (errorCode) {

      case 'FACE_NOT_RECOGNIZED':

        return 'Face not recognized. Please try again. '
            'If your face is not registered, '
            'contact the IT Team or HR Department.';

      case 'AMBIGUOUS_FACE_MATCH':

        return 'Unable to confirm your identity. '
            'Please try again or contact the IT Team.';

      case 'EMPLOYEE_NOT_REGISTERED':

        return 'Employee registration not found. '
            'Please contact the IT Team or HR Department.';

      case 'EMPLOYEE_PENDING_APPROVAL':

        return 'Your registration is pending approval. '
            'Please contact the HR Department.';

      case 'EMPLOYEE_REJECTED':

        return 'Your registration has been rejected. '
            'Please contact the HR Department.';

      case 'EMPLOYEE_INACTIVE':

        return 'Your employee profile is inactive. '
            'Please contact the HR Department.';

      case 'BIOMETRIC_INCOMPLETE':

        return 'Your biometric registration is incomplete. '
            'Please contact the IT Team or HR Department.';

      case 'EMPLOYEE_PROFILE_INCOMPLETE':

        return 'Your employee profile is incomplete. '
            'Please contact the HR Department.';

      case 'COMPANY_INACTIVE':

        return 'Your assigned company is inactive. '
            'Please contact the HR Department.';

      case 'DEPARTMENT_INACTIVE':

        return 'Your assigned department is inactive. '
            'Please contact the HR Department.';

      case 'ALREADY_CHECKED_IN':

        return 'You are already checked in.';

      case 'ALREADY_CHECKED_OUT':

        return 'You are already checked out.';

      case 'CHECK_IN_REQUIRED':

        return 'No active Check-In record found. '
            'Please check in first or contact HR '
            'if your previous attendance is missing.';

      case 'MINIMUM_PUNCH_INTERVAL':

        return 'Please wait a moment before '
            'recording your next attendance.';

      case 'ATTENDANCE_TIME_INVALID':

        return 'Attendance time is invalid. '
            'Please contact the IT Team.';

      case 'GPS_LOCATION_REQUIRED':

        return 'Please enable your device location '
            'and try again.';

      case 'GPS_COORDINATES_INVALID':

        return 'Unable to determine your location. '
            'Please try again.';

      case 'GPS_ACCURACY_LOW':

        return 'Unable to determine your accurate location. '
            'Please move to an open area and try again.';

      case 'GPS_LOCATION_EXPIRED':

        return 'Location verification expired. '
            'Please try again.';

      case 'GPS_TIMESTAMP_INVALID':

        return 'Please enable automatic date and time '
            'on your device and try again.';

      case 'MOCK_LOCATION_DETECTED':

        return 'Simulated location detected. '
            'Please disable mock location and try again.';

      case 'REQUEST_CONFLICT':

        return 'Attendance request conflict. '
            'Please contact the IT Team if your '
            'previous attendance is unconfirmed.';

      case 'SESSION_EXPIRED':

        return 'Your session has expired. '
            'Please log in again.';

      case 'ACCESS_DENIED':

        return 'You do not have permission to record '
            'attendance. Please contact the IT Team.';

      case 'SERVER_UNAVAILABLE':

        return 'Attendance server is unavailable. '
            'Please contact the IT Team.';

      case 'ATTENDANCE_RECORDING_FAILED':

        return 'Unable to record attendance. '
            'Please try again or contact the IT Team.';
    }

    // ==========================================
    // FALLBACK HTTP ERROR MESSAGES
    // ==========================================

    switch (statusCode) {

      case 400:

        return 'Invalid attendance information. '
            'Please try again.';

      case 401:

        return 'Your session has expired. '
            'Please log in again.';

      case 403:

        return 'Attendance is not permitted. '
            'Please contact the IT Team or HR Department.';

      case 404:

        return 'Attendance service is unavailable. '
            'Please contact the IT Team.';

      case 409:

        return 'Attendance could not be recorded '
            'due to a record conflict. Please contact HR.';

      case 422:

        return 'Unable to recognize your face. '
            'Please try again or contact the IT Team.';

      case 429:

        return 'Too many attendance attempts. '
            'Please wait and try again.';

      default:

        return 'Unable to record attendance. '
            'Please try again or contact the IT Team.';
    }
  }

  // ==========================================
  // KNOWN BACKEND BUSINESS ERROR CODES
  // ==========================================

  static const Set<String> _knownErrorCodes = {

    'FACE_NOT_RECOGNIZED',
    'AMBIGUOUS_FACE_MATCH',

    'EMPLOYEE_NOT_REGISTERED',
    'EMPLOYEE_PENDING_APPROVAL',
    'EMPLOYEE_REJECTED',
    'EMPLOYEE_INACTIVE',

    'BIOMETRIC_INCOMPLETE',
    'EMPLOYEE_PROFILE_INCOMPLETE',

    'COMPANY_INACTIVE',
    'DEPARTMENT_INACTIVE',

    'ALREADY_CHECKED_IN',
    'ALREADY_CHECKED_OUT',
    'CHECK_IN_REQUIRED',
    'MINIMUM_PUNCH_INTERVAL',
    'ATTENDANCE_TIME_INVALID',

    'GPS_LOCATION_REQUIRED',
    'GPS_COORDINATES_INVALID',
    'GPS_ACCURACY_LOW',
    'GPS_LOCATION_EXPIRED',
    'GPS_TIMESTAMP_INVALID',
    'MOCK_LOCATION_DETECTED',

    'REQUEST_CONFLICT',
    'SESSION_EXPIRED',
    'ACCESS_DENIED',
    'ATTENDANCE_RECORDING_FAILED',
    'SERVER_UNAVAILABLE',
  };

  // ==========================================
  // VALIDATE ATTENDANCE REQUEST
  // ==========================================

  void _validateRequest(
      AttendanceRequest request,
      ) {

    if (request.requestId.trim().isEmpty) {

      throw ApiException(
        'Unable to initialize attendance. '
            'Please try again.',
      );
    }

    if (request.attendanceType != 'CHECK_IN' &&
        request.attendanceType != 'CHECK_OUT') {

      throw ApiException(
        'Invalid attendance operation. '
            'Please try again.',
      );
    }

    if (request.modelVersion.trim().isEmpty) {

      throw ApiException(
        'Biometric application configuration is invalid. '
            'Please contact the IT Team.',
      );
    }

    if (request.embedding.length != 128) {

      throw ApiException(
        'Unable to process your face. Please try again.',
      );
    }

    if (request.embedding.any(
          (value) => !value.isFinite ||
          value.abs() > 1.000001,
    )) {

      throw ApiException(
        'Unable to process your face. Please try again.',
      );
    }

    final squaredNorm =
    request.embedding.fold<double>(

      0.0,

          (sum, value) => sum + value * value,
    );

    if ((squaredNorm - 1.0).abs() > 0.002) {

      throw ApiException(
        'Face verification failed. Please try again.',
      );
    }

    if (request.location.isEmpty) {

      throw ApiException(
        'Unable to retrieve your location. '
            'Please enable GPS and try again.',
      );
    }
  }
}
