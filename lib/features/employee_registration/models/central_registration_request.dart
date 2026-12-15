
import '../../face_enrollment/models/face_capture_result.dart';

class CentralRegistrationRequest {

  static const String supportedModelVersion =
      'qualcomm-mobilefacenet-aligned-v2';

  final String registrationId;

  final String fullName;

  final String modelVersion;

  final List<FaceCaptureResult> captures;

  CentralRegistrationRequest({
    required this.registrationId,
    required this.fullName,
    required this.modelVersion,
    required List<FaceCaptureResult> captures,
  }) : captures = List.unmodifiable(captures);


  // ==========================================
  // VALIDATE REGISTRATION
  // ==========================================

  bool get isValid {

    final uuidPattern = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-'
      r'[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
      r'[0-9a-fA-F]{12}$',
    );

    if (!uuidPattern.hasMatch(registrationId)) {
      return false;
    }

    if (fullName.trim().isEmpty ||
        fullName.trim().length > 150) {
      return false;
    }

    if (modelVersion != supportedModelVersion) {
      return false;
    }

    if (captures.length != 3) {
      return false;
    }

    final poses = captures
        .map((capture) =>
        capture.pose.name.toUpperCase())
        .toSet();

    if (poses.length != 3 ||
        !poses.containsAll({
          'FRONT',
          'RIGHT',
          'LEFT',
        })) {
      return false;
    }

    for (final capture in captures) {

      if (capture.embedding.length != 128) {
        return false;
      }

      double squaredNorm = 0;

      for (final value in capture.embedding) {

        if (!value.isFinite) {
          return false;
        }

        if (value.abs() > 1.000001) {
          return false;
        }

        squaredNorm += value * value;
      }

      if ((squaredNorm - 1.0).abs() > 0.001) {
        return false;
      }

      if (capture.capturedAt.isAfter(
        DateTime.now(),
      )) {
        return false;
      }
    }

    return true;
  }


  // ==========================================
  // CONVERT TO BACKEND JSON
  // ==========================================

  Map<String, dynamic> toJson() {

    return {

      'registrationId':
      registrationId.toUpperCase(),

      'fullName': fullName.trim(),

      'modelVersion': modelVersion,

      'templates': captures.map((capture) {

        return {

          'pose':
          capture.pose.name.toUpperCase(),

          'embedding':
          capture.embedding,

          'capturedAt':
          capture.capturedAt
              .toUtc()
              .toIso8601String(),
        };

      }).toList(),
    };
  }
}
