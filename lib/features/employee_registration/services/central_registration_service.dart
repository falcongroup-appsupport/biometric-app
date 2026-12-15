
import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter/foundation.dart';

import '../../../core/config/api_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

import '../models/central_registration_request.dart';
import '../models/central_registration_response.dart';

class CentralRegistrationService {

  final Dio _dio = ApiClient.instance.dio;

  final Uuid _uuid = const Uuid();


  // ==========================================
  // GENERATE REGISTRATION ID
  // ==========================================

  String generateRegistrationId() {

    return _uuid.v4().toUpperCase();
  }


  // ==========================================
  // REGISTER EMPLOYEE
  // ==========================================

  Future<CentralRegistrationResponse> registerEmployee(
      CentralRegistrationRequest request,
      ) async {

    if (!request.isValid) {

      throw const ApiException(
        'Invalid employee registration data',
      );
    }

    try {

      // ======================================
      // TIMESTAMP DEBUGGING - NEW
      // ======================================

      debugPrint(
        '========== TIMESTAMP VALIDATION ==========',
      );

      debugPrint(
        'Mobile Local: ${DateTime.now().toIso8601String()}',
      );

      debugPrint(
        'Mobile UTC: ${DateTime.now().toUtc().toIso8601String()}',
      );

      debugPrint(
        'Timezone Offset: ${DateTime.now().timeZoneOffset}',
      );

      for (final capture in request.captures) {

        debugPrint(
          'Pose: ${capture.pose.name}',
        );

        debugPrint(
          'Captured Local: '
              '${capture.capturedAt.toIso8601String()}',
        );

        debugPrint(
          'Captured UTC: '
              '${capture.capturedAt.toUtc().toIso8601String()}',
        );
      }

      final payload = request.toJson();

      final templates = payload['templates'] as List;

      for (final template in templates) {

        debugPrint(
          'Sending ${template['pose']}: '
              '${template['capturedAt']}',
        );
      }

      debugPrint(
        '==========================================',
      );


      // ======================================
      // SEND REGISTRATION REQUEST
      // ======================================

      final response = await _dio.post(

        ApiConfig.employeeRegistration,

        data: payload,
      );

      final body = response.data;

      if (body is! Map ||
          body['success'] != true ||
          body['data'] is! Map) {

        throw const ApiException(
          'Invalid registration response',
        );
      }

      final result =
      CentralRegistrationResponse.fromJson(

        Map<String, dynamic>.from(
          body['data'],
        ),
      );


      // ======================================
      // VERIFY REGISTRATION RESPONSE
      // ======================================

      if (result.registrationId.toUpperCase() !=
          request.registrationId.toUpperCase()) {

        throw const ApiException(
          'Registration response ID mismatch',
        );
      }

      if (!result.biometricCompleted ||
          result.totalTemplates != 3 ||
          result.embeddingDimension != 128 ||
          result.modelVersion != request.modelVersion ||
          result.employeeCode.isEmpty) {

        throw const ApiException(
          'Biometric registration could not be verified',
        );
      }

      debugPrint(
        'Registration completed successfully',
      );

      return result;

    } on DioException catch (error) {

      debugPrint(
        '========== REGISTRATION ERROR ==========',
      );

      debugPrint(
        'Status Code: ${error.response?.statusCode}',
      );

      debugPrint(
        'Response: ${error.response?.data}',
      );

      debugPrint(
        'Error Message: ${error.message}',
      );

      debugPrint(
        '========================================',
      );

      throw ApiException.fromDioException(error);
    }
  }
}
