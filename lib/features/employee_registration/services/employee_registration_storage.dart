
import 'dart:convert';

import 'package:falcon_biometrics/features/face_recognition/config/recognition_config.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/employee.dart';
import '../models/employee_registration_request.dart';

import '../../face_recognition/services/face_template_storage.dart';

import '../../face_recognition/utils/similarity_utils.dart';

class EmployeeRegistrationStorage {
  static final EmployeeRegistrationStorage _instance =
  EmployeeRegistrationStorage._internal();

  factory EmployeeRegistrationStorage() => _instance;

  EmployeeRegistrationStorage._internal();

  final FlutterSecureStorage _storage =
  const FlutterSecureStorage();

  static const String _storageKey =
      'falcon_registration_drafts_v2';

  Future<void> _operationQueue = Future.value();

  Future<T> _execute<T>(
      Future<T> Function() operation,
      ) {
    final task = _operationQueue.then(
          (_) => operation(),
    );

    _operationQueue = task.then<void>(
          (_) {},
      onError: (Object error, StackTrace stack) {},
    );

    return task;
  }

  // ==========================================
  // READ REGISTRATION RECORDS
  // ==========================================

  Future<List<Map<String, dynamic>>> _readRecords() async {
    final data = await _storage.read(
      key: _storageKey,
    );

    if (data == null || data.isEmpty) {
      return [];
    }

    final decoded = jsonDecode(data);

    if (decoded is! List) {
      throw StateError(
        'Invalid registration storage',
      );
    }

    return decoded.map(
          (item) => Map<String, dynamic>.from(
        item as Map,
      ),
    ).toList();
  }

  // ==========================================
  // SAVE EMPLOYEE AND BIOMETRICS TOGETHER
  // ==========================================

  Future<void> saveRegistration(
      Employee employee,
      EmployeeRegistrationRequest request,
      ) {
    return _execute(() async {
      if (!request.isValid ||
          employee.registrationId != request.registrationId) {
        throw StateError(
          'Invalid employee registration',
        );
      }

      final records = await _readRecords();

      final alreadyExists = records.any(
            (record) =>
        record['registrationId'] ==
            employee.registrationId,
      );

      if (alreadyExists) {
        throw StateError(
          'Registration already exists',
        );
      }

      // Check previously saved registration drafts.

      for (final record in records) {
        final existingRequest =
        Map<String, dynamic>.from(
          record['request'] as Map,
        );

        if (existingRequest['modelVersion'] !=
            request.modelVersion) {
          continue;
        }

        final existingCaptures =
        existingRequest['captures'] as List;

        for (final existing in existingCaptures) {
          final embedding =
          (existing['embedding'] as List)
              .map(
                (value) => (value as num).toDouble(),
          )
              .toList();

          for (final capture in request.captures) {
            final similarity =
            SimilarityUtils.cosineSimilarity(
              capture.embedding,
              embedding,
            );

            if (similarity >=
                RecognitionConfig.duplicateFaceThreshold) {
              throw StateError(
                'Potential duplicate face in an '
                    'existing registration draft',
              );
            }
          }
        }
      }

      // Check existing legacy biometric templates.

      final legacyTemplates =
      await FaceTemplateStorage().getAllTemplates();

      for (final template in legacyTemplates) {
        if (template.modelVersion != request.modelVersion) {
          continue;
        }

        for (final capture in request.captures) {
          final similarity =
          SimilarityUtils.cosineSimilarity(
            capture.embedding,
            template.embedding,
          );

          if (similarity >=
              RecognitionConfig.duplicateFaceThreshold) {
            throw StateError(
              'Potential duplicate face in '
                  'existing biometric records',
            );
          }
        }
      }

      records.add({
        'registrationId': employee.registrationId,
        'employee': employee.toJson(),
        'request': request.toJson(),
      });

      // One storage record contains both employee
      // information and biometric templates.

      await _storage.write(
        key: _storageKey,
        value: jsonEncode(records),
      );
    });
  }

  // ==========================================
  // GET ALL EMPLOYEES
  // ==========================================

  Future<List<Employee>> getAllEmployees() {
    return _execute(() async {
      final records = await _readRecords();

      return records.map(
            (record) => Employee.fromJson(
          Map<String, dynamic>.from(
            record['employee'] as Map,
          ),
        ),
      ).toList();
    });
  }

  // ==========================================
  // GET SINGLE EMPLOYEE
  // ==========================================

  Future<Employee?> getEmployee(
      String registrationId,
      ) {
    return _execute(() async {
      final records = await _readRecords();

      for (final record in records) {
        if (record['registrationId'] == registrationId) {
          return Employee.fromJson(
            Map<String, dynamic>.from(
              record['employee'] as Map,
            ),
          );
        }
      }

      return null;
    });
  }

  // ==========================================
  // GET EMPLOYEE COUNT
  // ==========================================

  Future<int> getEmployeeCount() async {
    final employees = await getAllEmployees();

    return employees.length;
  }

  // ==========================================
  // GET REQUEST FOR FUTURE SYNCHRONIZATION
  // ==========================================

  Future<Map<String, dynamic>?> getRegistrationPayload(
      String registrationId,
      ) {
    return _execute(() async {
      final records = await _readRecords();

      for (final record in records) {
        if (record['registrationId'] == registrationId) {
          return Map<String, dynamic>.from(
            record['request'] as Map,
          );
        }
      }

      return null;
    });
  }
}
