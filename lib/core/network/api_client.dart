import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/api_config.dart';
import '../../features/authentication/services/token_storage.dart';

class ApiClient {
  ApiClient._() {
    dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: ApiConfig.connectTimeout,
        receiveTimeout: ApiConfig.receiveTimeout,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        followRedirects: false,
      ),
    );

    debugPrint('================================');
    debugPrint('BACKEND API URL: ${ApiConfig.baseUrl}');
    debugPrint('================================');

    dio.interceptors.add(
      InterceptorsWrapper(

        // ATTACH JWT TOKEN AND LOG REQUEST

        onRequest: (options, handler) async {
          try {
            debugPrint('--------------------------------');
            debugPrint('API REQUEST: ${options.method}');
            debugPrint('API URL: ${options.uri}');
            debugPrint('--------------------------------');

            final requiresAuth =
                options.extra['requiresAuth'] != false;

            if (requiresAuth) {
              final token = await _tokenStorage.getToken();

              if (token != null && token.isNotEmpty) {
                options.headers['Authorization'] =
                'Bearer $token';
              }
            }

            handler.next(options);
          } catch (error) {
            debugPrint('API REQUEST PREPARATION FAILED');

            handler.reject(
              DioException(
                requestOptions: options,
                error: error,
              ),
            );
          }
        },

        // LOG SUCCESSFUL RESPONSE

        onResponse: (response, handler) {
          debugPrint('================================');
          debugPrint('API RESPONSE SUCCESS');
          debugPrint('API URL: ${response.requestOptions.uri}');
          debugPrint('STATUS CODE: ${response.statusCode}');
          debugPrint('================================');

          handler.next(response);
        },

        // HANDLE API ERRORS AND SESSION EXPIRATION

        onError: (error, handler) async {
          debugPrint('================================');
          debugPrint('API REQUEST FAILED');
          debugPrint('API ERROR TYPE: ${error.type}');
          debugPrint('API ERROR URL: ${error.requestOptions.uri}');
          debugPrint('API ERROR MESSAGE: ${error.message}');
          debugPrint('API ERROR STATUS: ${error.response?.statusCode}');
          debugPrint('================================');

          try {
            final requiresAuth =
                error.requestOptions.extra['requiresAuth'] != false;

            if (error.response?.statusCode == 401 &&
                requiresAuth) {

              final currentToken =
              await _tokenStorage.getToken();

              final requestToken =
              error.requestOptions.headers['Authorization'];

              if (currentToken != null &&
                  requestToken == 'Bearer $currentToken') {

                await _tokenStorage.clearToken();

                sessionExpired.value++;
              }
            }
          } catch (_) {
            debugPrint('SESSION EXPIRATION HANDLING FAILED');
          } finally {
            handler.next(error);
          }
        },
      ),
    );
  }

  // SINGLETON INSTANCE

  static final ApiClient instance = ApiClient._();

  final TokenStorage _tokenStorage = TokenStorage.instance;

  late final Dio dio;

  final ValueNotifier<int> sessionExpired =
  ValueNotifier<int>(0);
}