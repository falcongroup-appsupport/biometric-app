import '../config/location_config.dart';

import '../models/attendance_location.dart';
import '../models/location_validation_result.dart';

class LocationValidationService {

  LocationValidationResult validate(
      AttendanceLocation location,
      ) {

    // ========================================
    // 1. VALIDATE COORDINATES
    // ========================================

    if (!location.latitude.isFinite ||
        !location.longitude.isFinite ||
        location.latitude < -90 ||
        location.latitude > 90 ||
        location.longitude < -180 ||
        location.longitude > 180) {

      return LocationValidationResult.failure(
        status:
        LocationValidationStatus.invalidCoordinates,

        message: 'Invalid GPS coordinates',

        location: location,
      );
    }

    // ========================================
    // 2. VALIDATE MOCK LOCATION
    // ========================================

    if (LocationConfig.rejectMockLocation &&
        location.isMocked) {

      return LocationValidationResult.failure(
        status: LocationValidationStatus.mockLocation,

        message:
        'Mock GPS location detected. '
            'Disable fake location and try again.',

        location: location,
      );
    }

    // ========================================
    // 3. VALIDATE ACCURACY
    // ========================================

    if (!location.accuracy.isFinite ||
        location.accuracy <= 0 ||
        location.accuracy >
            LocationConfig.maximumAccuracyMeters) {

      return LocationValidationResult.failure(
        status:
        LocationValidationStatus.poorAccuracy,

        message:
        'GPS accuracy is insufficient. '
            'Move to an open area and try again.',

        location: location,
      );
    }

    // ========================================
    // 4. VALIDATE CAPTURE TIMESTAMP
    // ========================================

    final now = DateTime.now().toUtc();

    final capturedAt =
    location.capturedAt.toUtc();

    final maximumFutureTime = now.add(
      LocationConfig.maximumFutureClockSkew,
    );

    if (capturedAt.isAfter(maximumFutureTime)) {

      return LocationValidationResult.failure(
        status:
        LocationValidationStatus.invalidTimestamp,

        message: 'Invalid GPS capture timestamp',

        location: location,
      );
    }

    // ========================================
    // 5. VALIDATE LOCATION FRESHNESS
    // ========================================

    final age = now.difference(capturedAt);

    if (age > LocationConfig.maximumLocationAge) {

      return LocationValidationResult.failure(
        status:
        LocationValidationStatus.expiredLocation,

        message:
        'GPS location has expired. '
            'Capture a new location.',

        location: location,
      );
    }

    // ========================================
    // 6. VALIDATE ALTITUDE
    // ========================================

    if (!location.altitude.isFinite) {
      return LocationValidationResult.failure(
        status:
        LocationValidationStatus.unavailable,

        message: 'Invalid altitude information',

        location: location,
      );
    }

    // ========================================
    // 7. LOCATION VALID
    // ========================================

    return LocationValidationResult.success(
      location,
    );
  }
}