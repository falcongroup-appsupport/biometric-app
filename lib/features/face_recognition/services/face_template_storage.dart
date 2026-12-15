
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/face_embedding.dart';

import '../../face_enrollment/models/face_enrollment_result.dart';

class FaceTemplateStorage {
  static final FaceTemplateStorage _instance =
  FaceTemplateStorage._internal();

  factory FaceTemplateStorage() => _instance;

  FaceTemplateStorage._internal();

  final FlutterSecureStorage _storage =
  const FlutterSecureStorage();

  static const String _storageKey =
      'falcon_biometric_templates_v1';

  Future<void> _operationQueue = Future.value();

  // Serialize storage operations.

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

  // Read all stored templates.

  Future<List<FaceEmbedding>> _readTemplates() async {
    final storedData = await _storage.read(
      key: _storageKey,
    );

    if (storedData == null || storedData.isEmpty) {
      return [];
    }

    final decoded = jsonDecode(storedData);

    if (decoded is! List) {
      throw StateError(
        'Invalid biometric storage format',
      );
    }

    return decoded.map<FaceEmbedding>(
          (item) => FaceEmbedding.fromJson(
        Map<String, dynamic>.from(item as Map),
      ),
    ).toList();
  }

  // Write all templates.

  Future<void> _writeTemplates(
      List<FaceEmbedding> templates,
      ) async {
    final encoded = jsonEncode(
      templates.map(
            (template) => template.toJson(),
      ).toList(),
    );

    await _storage.write(
      key: _storageKey,
      value: encoded,
    );
  }

  // Get all templates.

  Future<List<FaceEmbedding>> getAllTemplates() {
    return _execute(() async {
      return _readTemplates();
    });
  }

  // Get employee-specific templates.

  Future<List<FaceEmbedding>> getEmployeeTemplates(
      String employeeCode,
      ) {
    return _execute(() async {
      final templates = await _readTemplates();

      final code =
      employeeCode.trim().toUpperCase();

      return templates.where(
            (template) =>
        template.employeeCode == code,
      ).toList();
    });
  }

  // Check whether employee is already registered.

  Future<bool> isEmployeeRegistered(
      String employeeCode,
      ) {
    return _execute(() async {
      final templates = await _readTemplates();

      final code =
      employeeCode.trim().toUpperCase();

      return templates.any(
            (template) =>
        template.employeeCode == code,
      );
    });
  }

  // Save employee enrollment.

  Future<void> saveEnrollment(
      FaceEnrollmentResult result,
      ) {
    return _execute(() async {
      if (!result.isCompleted) {
        throw StateError(
          'Face enrollment is incomplete',
        );
      }

      final employeeCode =
      result.employeeCode.trim().toUpperCase();

      if (employeeCode.isEmpty) {
        throw StateError(
          'Employee code is required',
        );
      }

      final existingTemplates =
      await _readTemplates();

      final alreadyRegistered =
      existingTemplates.any(
            (template) =>
        template.employeeCode == employeeCode,
      );

      if (alreadyRegistered) {
        throw StateError(
          'Employee $employeeCode is already registered',
        );
      }

      final newTemplates = result.captures.map(
            (capture) {
          if (capture.embedding.length != 128 ||
              capture.embedding.any(
                    (value) => !value.isFinite,
              )) {
            throw StateError(
              'Invalid biometric embedding',
            );
          }

          final hasNonZeroValue =
          capture.embedding.any(
                (value) => value != 0,
          );

          if (!hasNonZeroValue) {
            throw StateError(
              'Empty biometric embedding',
            );
          }

          return FaceEmbedding(
            employeeCode: employeeCode,

            pose: capture.pose.name,

            embedding: capture.embedding,

            modelVersion: result.modelVersion,

            createdAt: capture.capturedAt,
          );
        },
      ).toList();

      existingTemplates.addAll(newTemplates);

      await _writeTemplates(existingTemplates);
    });
  }

  // Get all registered employee codes.

  Future<List<String>> getRegisteredEmployees() {
    return _execute(() async {
      final templates = await _readTemplates();

      final employees = templates.map(
            (template) => template.employeeCode,
      ).toSet().toList();

      employees.sort();

      return employees;
    });
  }

  // Get total registered employees.

  Future<int> getEmployeeCount() {
    return _execute(() async {
      final templates = await _readTemplates();

      return templates.map(
            (template) => template.employeeCode,
      ).toSet().length;
    });
  }

  // Get total biometric templates.

  Future<int> getTemplateCount() {
    return _execute(() async {
      final templates = await _readTemplates();

      return templates.length;
    });
  }

  // Delete one employee's templates.

  Future<void> deleteEmployee(
      String employeeCode,
      ) {
    return _execute(() async {
      final templates = await _readTemplates();

      final code =
      employeeCode.trim().toUpperCase();

      templates.removeWhere(
            (template) =>
        template.employeeCode == code,
      );

      if (templates.isEmpty) {
        await _storage.delete(key: _storageKey);
      } else {
        await _writeTemplates(templates);
      }
    });
  }

  // Clear all biometric templates.

  Future<void> clearAllTemplates() {
    return _execute(() async {
      await _storage.delete(
        key: _storageKey,
      );
    });
  }
}
