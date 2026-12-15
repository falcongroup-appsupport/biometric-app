


import 'package:dio/dio.dart';
import 'package:falcon_biometrics/core/config/api_config.dart';
import 'package:falcon_biometrics/core/network/api_client.dart';
import 'package:falcon_biometrics/core/network/api_exception.dart';
import 'package:falcon_biometrics/features/employee_registration/models/central_employee.dart';

class CentralEmployeeService {

  final Dio _dio = ApiClient.instance.dio;

  // ==========================================
  // GET ALL EMPLOYEES
  // ==========================================

  Future<List<CentralEmployee>> getAllEmployees() {

    return _getEmployeeList(
      ApiConfig.employees,
    );
  }

  // ==========================================
  // GET PENDING EMPLOYEES
  // ==========================================

  Future<List<CentralEmployee>> getPendingEmployees() {

    return _getEmployeeList(
      ApiConfig.pendingEmployees,
    );
  }

  // ==========================================
  // GET APPROVED EMPLOYEES
  // ==========================================

  Future<List<CentralEmployee>> getApprovedEmployees() {

    return _getEmployeeList(
      ApiConfig.approvedEmployees,
    );
  }

  // ==========================================
  // FILTER BY STATUS
  // ==========================================

  Future<List<CentralEmployee>> getByStatus(
      String status,
      ) {

    return _getEmployeeList(

      ApiConfig.employeeStatus,

      queryParameters: {
        'status': status.trim().toUpperCase(),
      },
    );
  }

  // ==========================================
  // SEARCH EMPLOYEES
  // ==========================================

  Future<List<CentralEmployee>> searchEmployees(
      String keyword,
      ) {

    if (keyword.trim().isEmpty) {
      return getAllEmployees();
    }

    return _getEmployeeList(

      ApiConfig.employeeSearch,

      queryParameters: {
        'keyword': keyword.trim(),
      },
    );
  }

  // ==========================================
  // GET BY COMPANY
  // ==========================================

  Future<List<CentralEmployee>> getByCompany(
      int companyId,
      ) {

    return _getEmployeeList(
      '${ApiConfig.employees}/company/$companyId',
    );
  }

  // ==========================================
  // GET BY DEPARTMENT
  // ==========================================

  Future<List<CentralEmployee>> getByDepartment(
      int departmentId,
      ) {

    return _getEmployeeList(
      '${ApiConfig.employees}/department/$departmentId',
    );
  }

  // ==========================================
  // GET EMPLOYEE DETAILS
  // ==========================================

  Future<CentralEmployee> getEmployeeById(
      int employeeId,
      ) async {

    try {

      final response = await _dio.get(
        '${ApiConfig.employees}/$employeeId',
      );

      final body = response.data;

      if (body is! Map ||
          body['success'] != true ||
          body['data'] is! Map) {

        throw const ApiException(
          'Invalid employee response',
        );
      }

      return CentralEmployee.fromJson(
        Map<String, dynamic>.from(body['data']),
      );

    } on DioException catch (error) {

      throw ApiException.fromDioException(error);
    }
  }

  // ==========================================
  // COMMON LIST REQUEST
  // ==========================================

  Future<List<CentralEmployee>> _getEmployeeList(

      String endpoint, {

        Map<String, dynamic>? queryParameters,

      }) async {

    try {

      final response = await _dio.get(

        endpoint,

        queryParameters: queryParameters,
      );

      final body = response.data;

      if (body is! Map ||
          body['success'] != true ||
          body['data'] is! List) {

        throw const ApiException(
          'Invalid employee list response',
        );
      }

      final List<dynamic> employees = body['data'];

      return employees.map((item) {

        return CentralEmployee.fromJson(
          Map<String, dynamic>.from(item as Map),
        );

      }).toList();

    } on DioException catch (error) {

      throw ApiException.fromDioException(error);
    }
  }
}
