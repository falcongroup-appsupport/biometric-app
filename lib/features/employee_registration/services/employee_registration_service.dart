
import 'package:uuid/uuid.dart';

import '../models/employee.dart';
import '../models/registration_status.dart';
import '../models/employee_registration_request.dart';

import 'employee_registration_storage.dart';

import '../../face_recognition/services/biometric_validation_service.dart';
import '../../face_recognition/services/face_embedding_service.dart';

class EmployeeRegistrationService {
  final EmployeeRegistrationStorage _storage =
  EmployeeRegistrationStorage();

  final BiometricValidationService _validationService =
  BiometricValidationService();

  final Uuid _uuid = const Uuid();

  // ==========================================
  // GENERATE TEMPORARY REGISTRATION ID
  // ==========================================

  String generateRegistrationId() {
    return _uuid.v4().toUpperCase();
  }

  // ==========================================
  // VALIDATE EMPLOYEE NAME
  // ==========================================

  void validateEmployeeName(String fullName) {
    final name = fullName.trim();

    if (name.isEmpty) {
      throw StateError(
        'Employee name is required',
      );
    }

    if (name.length > 150) {
      throw StateError(
        'Employee name is too long',
      );
    }
  }

  // ==========================================
  // PREPARE REGISTRATION
  // ==========================================

  Employee prepareRegistration(
      EmployeeRegistrationRequest request,
      ) {
    validateEmployeeName(request.fullName);

    if (!request.isValid) {
      throw StateError(
        'Employee registration is incomplete',
      );
    }

    if (request.modelVersion !=
        FaceEmbeddingService.modelVersion) {
      throw StateError(
        'Incompatible biometric model',
      );
    }

    final mobile = request.mobileNumber?.trim();

    if (mobile != null && mobile.length > 30) {
      throw StateError(
        'Invalid mobile number',
      );
    }

    return Employee(
      registrationId: request.registrationId,

      employeeCode: null,

      fullName: request.fullName.trim(),

      mobileNumber:
      mobile == null || mobile.isEmpty
          ? null
          : mobile,

      companyId: null,

      departmentId: null,

      registrationStatus:
      RegistrationStatus.draft,

      totalTemplates: request.totalTemplates,

      registeredAt: request.registeredAt,

      isSynchronized: false,
    );
  }

  // ==========================================
  // SAVE REGISTRATION DRAFT
  // ==========================================

  Future<Employee> saveRegistrationDraft(
      EmployeeRegistrationRequest request,
      ) async {
    final employee = prepareRegistration(request);

    final validation =
    await _validationService.validateEnrollment(
      employeeCode: request.registrationId,

      captures: request.captures,
    );

    if (!validation.isValid) {
      throw StateError(
        validation.message,
      );
    }

    await _storage.saveRegistration(
      employee,
      request,
    );

    return employee;
  }

  // ==========================================
  // GET ALL REGISTRATIONS
  // ==========================================

  Future<List<Employee>> getAllEmployees() {
    return _storage.getAllEmployees();
  }

  // ==========================================
  // GET EMPLOYEE
  // ==========================================

  Future<Employee?> getEmployee(
      String registrationId,
      ) {
    return _storage.getEmployee(
      registrationId,
    );
  }

  Future<int> getEmployeeCount() {
    return _storage.getEmployeeCount();
  }
}
