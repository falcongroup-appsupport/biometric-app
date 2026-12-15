
import '../../face_recognition/models/face_embedding.dart';

class RegisteredEmployee {
  final String employeeCode;

  final List<FaceEmbedding> templates;

  RegisteredEmployee({
    required this.employeeCode,
    required List<FaceEmbedding> templates,
  }) : templates = List.unmodifiable(templates);

  int get templateCount => templates.length;

  int get totalFeatures {
    return templates.fold<int>(
      0,
          (total, template) =>
      total + template.embedding.length,
    );
  }

  List<String> get registeredPoses {
    return templates
        .map((template) => template.pose)
        .toSet()
        .toList();
  }

  List<String> get modelVersions {
    return templates
        .map((template) => template.modelVersion)
        .toSet()
        .toList();
  }

  bool get isComplete {
    final poses = registeredPoses.toSet();

    return templates.length == 3 &&
        poses.containsAll({
          'front',
          'right',
          'left',
        }) &&
        modelVersions.length == 1 &&
        templates.every(
              (template) =>
          template.embedding.length == 128 &&
              template.embedding.every(
                    (value) => value.isFinite,
              ) &&
              template.embedding.any(
                    (value) => value != 0,
              ),
        );
  }

  DateTime? get registeredAt {
    if (templates.isEmpty) return null;

    return templates
        .map((template) => template.createdAt)
        .reduce(
          (first, second) =>
      first.isBefore(second)
          ? first
          : second,
    );
  }

  DateTime? get lastCapturedAt {
    if (templates.isEmpty) return null;

    return templates
        .map((template) => template.createdAt)
        .reduce(
          (first, second) =>
      first.isAfter(second)
          ? first
          : second,
    );
  }
}
