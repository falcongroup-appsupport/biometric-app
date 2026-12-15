
import '../../face_recognition/models/face_embedding.dart';

import '../../face_recognition/services/face_template_storage.dart';

import '../models/registered_employee.dart';

class EmployeeRegistryService {
  final FaceTemplateStorage _storage =
  FaceTemplateStorage();

  Future<List<RegisteredEmployee>>
  getRegisteredEmployees() async {

    final templates =
    await _storage.getAllTemplates();

    final Map<String, List<FaceEmbedding>>
    groupedTemplates = {};

    for (final template in templates) {
      groupedTemplates
          .putIfAbsent(
        template.employeeCode,
            () => [],
      )
          .add(template);
    }

    final employees = groupedTemplates.entries
        .map(
          (entry) => RegisteredEmployee(
        employeeCode: entry.key,
        templates: entry.value,
      ),
    )
        .toList();

    employees.sort(
          (first, second) => first.employeeCode
          .compareTo(second.employeeCode),
    );

    return employees;
  }

  Future<RegisteredEmployee?> getEmployee(
      String employeeCode,
      ) async {
    final templates =
    await _storage.getEmployeeTemplates(
      employeeCode,
    );

    if (templates.isEmpty) {
      return null;
    }

    return RegisteredEmployee(
      employeeCode: templates.first.employeeCode,
      templates: templates,
    );
  }

  Future<void> deleteEmployee(
      String employeeCode,
      ) async {
    await _storage.deleteEmployee(employeeCode);
  }

  Future<int> getEmployeeCount() {
    return _storage.getEmployeeCount();
  }

  Future<int> getTemplateCount() {
    return _storage.getTemplateCount();
  }
}
