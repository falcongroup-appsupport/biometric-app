import 'package:dio/dio.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(
      this.message, {
        this.statusCode,
      });

  factory ApiException.fromDioException(
      DioException error,
      ) {
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;

    if (statusCode == 401) {
      return const ApiException(
        'Invalid credentials or session expired',
        statusCode: 401,
      );
    }

    if (statusCode == 403) {
      return const ApiException(
        'Access denied',
        statusCode: 403,
      );
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return const ApiException(
        'Connection timed out',
      );
    }

    if (error.type == DioExceptionType.connectionError) {
      return const ApiException(
        'Unable to connect to server',
      );
    }

    if (statusCode != null && statusCode >= 500) {
      return ApiException(
        'Internal server error',
        statusCode: statusCode,
      );
    }

    if (data is Map && data['message'] is String) {
      return ApiException(
        data['message'],
        statusCode: statusCode,
      );
    }

    return ApiException(
      'Something went wrong',
      statusCode: statusCode,
    );
  }

  @override
  String toString() => message;
}