import 'attendance_location.dart';

enum LocationValidationStatus {
  valid,
  invalidCoordinates,
  poorAccuracy,
  mockLocation,
  expiredLocation,
  invalidTimestamp,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  timeout,
  unavailable,
}

class LocationValidationResult {
  final bool isValid;

  final LocationValidationStatus status;

  final String message;

  final AttendanceLocation? location;

  const LocationValidationResult({
    required this.isValid,
    required this.status,
    required this.message,
    this.location,
  });

  factory LocationValidationResult.success(
      AttendanceLocation location,
      ) {
    return LocationValidationResult(
      isValid: true,
      status: LocationValidationStatus.valid,
      message: 'Location successfully verified',
      location: location,
    );
  }

  factory LocationValidationResult.failure({
    required LocationValidationStatus status,
    required String message,
    AttendanceLocation? location,
  }) {
    return LocationValidationResult(
      isValid: false,
      status: status,
      message: message,
      location: location,
    );
  }
}