
import 'package:dio/dio.dart';

import '../../../core/config/api_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

import '../models/auth_user.dart';
import '../models/login_response.dart';

import 'token_storage.dart';

class AuthService {

  final Dio _dio = ApiClient.instance.dio;

  final TokenStorage _tokenStorage =
      TokenStorage.instance;


  // =====================================================
  // 1. LOGIN
  // =====================================================

  Future<AuthUser> login({

    required String username,

    required String password,

  }) async {

    if (username.trim().isEmpty ||
        password.isEmpty) {

      throw const ApiException(
        'Username and password are required',
      );
    }

    try {

      final response = await _dio.post(

        ApiConfig.login,

        data: {
          'username': username.trim(),
          'password': password,
        },

        options: Options(
          extra: {
            'requiresAuth': false,
          },
        ),
      );


      final body = response.data;


      // VALIDATE API RESPONSE

      if (body is! Map ||
          body['success'] != true ||
          body['data'] is! Map) {

        throw const ApiException(
          'Invalid login response',
        );
      }


      // CONVERT JSON TO MODEL

      final result = LoginResponse.fromJson(
        Map<String, dynamic>.from(body['data']),
      );


      // VALIDATE TOKEN

      if (result.accessToken.isEmpty) {

        throw const ApiException(
          'Access token not received',
        );
      }


      // SAVE TOKEN SECURELY

      await _tokenStorage.saveToken(
        result.accessToken,
      );


      // RETURN AUTHENTICATED USER

      return result.user;

    } on DioException catch (error) {

      throw ApiException.fromDioException(error);
    }
  }


  // =====================================================
  // 2. GET CURRENT AUTHENTICATED USER
  // =====================================================

  Future<AuthUser> getCurrentUser() async {

    try {

      final response = await _dio.get(
        ApiConfig.currentUser,
      );

      final body = response.data;

      if (body is! Map ||
          body['success'] != true ||
          body['data'] is! Map) {

        throw const ApiException(
          'Unable to retrieve user details',
        );
      }

      return AuthUser.fromJson(
        Map<String, dynamic>.from(body['data']),
      );

    } on DioException catch (error) {

      throw ApiException.fromDioException(error);
    }
  }


  // =====================================================
  // 3. RESTORE SAVED SESSION
  // =====================================================

  Future<AuthUser?> restoreSession() async {

    final token = await _tokenStorage.getToken();

    if (token == null || token.isEmpty) {

      return null;
    }

    try {

      return await getCurrentUser();

    } on ApiException catch (error) {

      if (error.statusCode == 401) {

        await _tokenStorage.clearToken();

        return null;
      }

      // Keep token if server is temporarily unavailable

      rethrow;
    }
  }


  // =====================================================
  // 4. CHECK SAVED TOKEN
  // =====================================================

  Future<bool> hasSavedToken() async {

    return await _tokenStorage.hasToken();
  }


  // =====================================================
  // 5. LOGOUT
  // =====================================================

  Future<void> logout() async {

    await _tokenStorage.clearToken();
  }
}
