import 'package:dio/dio.dart';

import '../../../core/config/api_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

import '../models/biometric_status.dart';
import '../models/reenrollment_request.dart';

class BiometricReenrollmentService {
  final Dio _dio = ApiClient.instance.dio;

  // ==========================================
  // 1. GET BIOMETRIC STATUS
  // ==========================================

  Future<BiometricStatus> getStatus(
      int employeeId,
      ) async {
    try {
      final response = await _dio.get(
        ApiConfig.biometricStatus(employeeId),
      );

      final status = BiometricStatus.fromJson(
        _extractData(response.data),
      );

      if (status.employeeId != employeeId) {
        throw ApiException(
          'Employee ID mismatch',
        );
      }

      return status;

    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  // ==========================================
  // 2. RESET BIOMETRICS
  // ==========================================

  Future<BiometricStatus> resetBiometrics({
    required int employeeId,
    required String reason,
    required bool confirmed,
  }) async {
    final normalizedReason = reason.trim();

    if (normalizedReason.length < 5 ||
        normalizedReason.length > 500) {
      throw ApiException(
        'Reset reason must contain 5 to 500 characters',
      );
    }

    if (!confirmed) {
      throw ApiException(
        'Biometric reset must be confirmed',
      );
    }

    try {
      final response = await _dio.post(
        ApiConfig.biometricReset(employeeId),

        data: {
          'reason': normalizedReason,
          'confirmed': confirmed,
        },
      );

      final data = _extractData(response.data);

      if (data['employeeId'] != employeeId) {
        throw ApiException(
          'Employee ID mismatch',
        );
      }

      return await getStatus(employeeId);

    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  // ==========================================
  // 3. RE-ENROLL EMPLOYEE
  // ==========================================

  Future<BiometricStatus> reenrollEmployee({
    required int employeeId,
    required ReenrollmentRequest request,
  }) async {
    if (!request.isValid) {
      throw ApiException(
        'Invalid biometric templates',
      );
    }

    final currentStatus =
    await getStatus(employeeId);

    if (!currentStatus.canReenroll) {
      throw ApiException(
        'Employee is not eligible for re-enrollment',
      );
    }

    try {
      final response = await _dio.post(
        ApiConfig.biometricReenrollment(employeeId),

        data: request.toJson(),
      );

      final result = BiometricStatus.fromJson(
        _extractData(response.data),
      );

      if (result.employeeId != employeeId ||
          !result.biometricCompleted ||
          result.totalTemplates != 3 ||
          result.embeddingDimension != 128 ||
          result.modelVersion != request.modelVersion) {

        throw ApiException(
          'Unexpected biometric enrollment response',
        );
      }

      return result;

    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  // ==========================================
  // 4. GET RESET HISTORY
  // ==========================================

  Future<Map<String, dynamic>> getResetHistory({
    required int employeeId,
    int page = 0,
    int size = 20,
  }) async {
    try {
      final response = await _dio.get(
        ApiConfig.biometricResetHistory(employeeId),

        queryParameters: {
          'page': page,
          'size': size,
        },
      );

      return _extractData(response.data);

    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  // ==========================================
  // 5. EXTRACT API RESPONSE
  // ==========================================

  Map<String, dynamic> _extractData(
      dynamic response,
      ) {
    if (response is! Map) {
      throw ApiException(
        'Invalid server response',
      );
    }

    if (response['success'] != true) {
      throw ApiException(
        response['message']?.toString() ??
            'Operation failed',
      );
    }

    final data = response['data'];

    if (data is! Map) {
      throw ApiException(
        'Invalid response data',
      );
    }

    return Map<String, dynamic>.from(data);
  }
}