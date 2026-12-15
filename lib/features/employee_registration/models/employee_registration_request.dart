import '../../face_enrollment/models/face_capture_result.dart';
import '../../face_enrollment/models/face_pose.dart';

class EmployeeRegistrationRequest {
  final String registrationId;

  final String fullName;

  final String? mobileNumber;

  final String modelVersion;

  final List<FaceCaptureResult> captures;

  final DateTime registeredAt;

  EmployeeRegistrationRequest({
    required this.registrationId,
    required this.fullName,
    this.mobileNumber,
    required this.modelVersion,
    required List<FaceCaptureResult> captures,
    required this.registeredAt,
  }) : captures = List.unmodifiable(captures);

  int get totalTemplates => captures.length;

  bool get isValid {
    final poses = captures.map((capture) => capture.pose).toSet();

    return registrationId.trim().isNotEmpty &&
        fullName.trim().isNotEmpty &&
        fullName.trim().length <= 150 &&
        modelVersion.trim().isNotEmpty &&
        captures.length == 3 &&
        poses.containsAll(FacePose.values) &&
        captures.every(
          (capture) =>
              capture.embedding.length == 128 &&
              capture.embedding.every((value) => value.isFinite) &&
              capture.embedding.any((value) => value != 0),
        );
  }

  Map<String, dynamic> toJson() {
    return {
      'registrationId': registrationId,

      'fullName': fullName.trim(),

      'mobileNumber': mobileNumber?.trim(),

      'modelVersion': modelVersion,

      'registeredAt': registeredAt.toUtc().toIso8601String(),

      'captures': captures.map((capture) => capture.toJson()).toList(),
    };
  }
}
