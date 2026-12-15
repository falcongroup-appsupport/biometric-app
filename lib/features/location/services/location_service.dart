import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart' as geo;

import '../config/location_config.dart';

import '../models/attendance_location.dart';
import '../models/location_validation_result.dart';

import 'location_permission_service.dart';
import 'location_validation_service.dart';

class LocationService {

  final LocationPermissionService _permissionService =
  LocationPermissionService();

  final LocationValidationService _validationService =
  LocationValidationService();

  // Geocoding 5.0.1 instance
  late final geo.Geocoding _geocoding =
  geo.Geocoding();

  bool _isProcessing = false;

  bool get isProcessing => _isProcessing;

  // ==========================================
  // CAPTURE CURRENT LOCATION
  // ==========================================

  Future<LocationValidationResult>
  captureLocation() async {

    if (_isProcessing) {
      return LocationValidationResult.failure(
        status: LocationValidationStatus.unavailable,

        message:
        'Location capture is already in progress',
      );
    }

    _isProcessing = true;

    try {

      // ======================================
      // STEP 1: CHECK LOCATION PERMISSION
      // ======================================

      final access =
      await _permissionService.checkAccess();

      switch (access) {

        case LocationAccessStatus.serviceDisabled:

          return LocationValidationResult.failure(
            status:
            LocationValidationStatus.serviceDisabled,

            message:
            'Please enable GPS location services',
          );

        case LocationAccessStatus.denied:

          return LocationValidationResult.failure(
            status:
            LocationValidationStatus.permissionDenied,

            message:
            'Location permission is required',
          );

        case LocationAccessStatus.deniedForever:

          return LocationValidationResult.failure(
            status:
            LocationValidationStatus
                .permissionDeniedForever,

            message:
            'Enable location permission '
                'from application settings',
          );

        case LocationAccessStatus.unavailable:

          return LocationValidationResult.failure(
            status:
            LocationValidationStatus.unavailable,

            message:
            'Unable to determine location permission',
          );

        case LocationAccessStatus.granted:
          break;
      }

      // ======================================
      // STEP 2: GET CURRENT GPS POSITION
      // ======================================

      const settings = LocationSettings(
        accuracy: LocationAccuracy.high,

        distanceFilter: 0,

        timeLimit: LocationConfig.locationTimeout,
      );

      final position =
      await Geolocator.getCurrentPosition(
        locationSettings: settings,
      );

      // ======================================
      // STEP 3: CREATE LOCATION MODEL
      // ======================================

      AttendanceLocation location =
      AttendanceLocation(

        latitude: position.latitude,

        longitude: position.longitude,

        accuracy: position.accuracy,

        altitude: position.altitude,

        isMocked: position.isMocked,

        capturedAt: position.timestamp.toUtc(),
      );

      // ======================================
      // STEP 4: VALIDATE GPS LOCATION
      // ======================================

      final validation =
      _validationService.validate(location);

      if (!validation.isValid) {
        return validation;
      }

      // ======================================
      // STEP 5: GET LOCATION ADDRESS
      // ======================================

      if (LocationConfig.enableAddressLookup) {

        final address = await _getAddress(
          location.latitude,
          location.longitude,
        );

        location = location.withAddress(address);
      }

      // ======================================
      // STEP 6: FINAL VALIDATION
      // ======================================

      return _validationService.validate(location);

    } on TimeoutException {

      return LocationValidationResult.failure(
        status: LocationValidationStatus.timeout,

        message:
        'GPS location request timed out. '
            'Please try again.',
      );

    } on LocationServiceDisabledException {

      return LocationValidationResult.failure(
        status:
        LocationValidationStatus.serviceDisabled,

        message:
        'GPS location services are disabled',
      );

    } on PermissionDeniedException {

      return LocationValidationResult.failure(
        status:
        LocationValidationStatus.permissionDenied,

        message:
        'Location permission denied',
      );

    } catch (_) {

      return LocationValidationResult.failure(
        status:
        LocationValidationStatus.unavailable,

        message:
        'Unable to capture current location. '
            'Please try again.',
      );

    } finally {

      _isProcessing = false;
    }
  }

  // ==========================================
  // REVERSE GEOCODING
  // GEOCODING VERSION 5.0.1
  // ==========================================

  Future<String?> _getAddress(
      double latitude,
      double longitude,
      ) async {

    try {

      final placemarks =
      await _geocoding.placemarkFromCoordinates(
        latitude,
        longitude,
      ).timeout(
        LocationConfig.addressLookupTimeout,
      );

      if (placemarks.isEmpty) {
        return null;
      }

      final place = placemarks.first;

      final addressParts = <String?>[
        place.street,
        place.subLocality,
        place.locality,
        place.administrativeArea,
        place.country,
      ];

      final uniqueParts = addressParts
          .whereType<String>()
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty)
          .toSet()
          .toList();

      if (uniqueParts.isEmpty) {
        return null;
      }

      return uniqueParts.join(', ');

    } catch (_) {

      // Address lookup is optional.
      // GPS coordinates remain available.

      return null;
    }
  }

  // ==========================================
  // OPEN LOCATION SETTINGS
  // ==========================================

  Future<bool> openLocationSettings() {

    return _permissionService.openLocationSettings();
  }

  // ==========================================
  // OPEN APPLICATION SETTINGS
  // ==========================================

  Future<bool> openAppSettings() {

    return _permissionService.openAppSettings();
  }
}