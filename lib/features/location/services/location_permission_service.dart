import 'package:geolocator/geolocator.dart';

enum LocationAccessStatus {
  granted,
  serviceDisabled,
  denied,
  deniedForever,
  unavailable,
}

class LocationPermissionService {

  // ==========================================
  // CHECK GPS AND PERMISSION
  // ==========================================

  Future<LocationAccessStatus> checkAccess({
    bool requestIfDenied = true,
  }) async {
    final serviceEnabled =
    await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      return LocationAccessStatus.serviceDisabled;
    }

    LocationPermission permission =
    await Geolocator.checkPermission();

    if (permission == LocationPermission.denied &&
        requestIfDenied) {

      permission =
      await Geolocator.requestPermission();
    }

    switch (permission) {
      case LocationPermission.always:

      case LocationPermission.whileInUse:
        return LocationAccessStatus.granted;

      case LocationPermission.denied:
        return LocationAccessStatus.denied;

      case LocationPermission.deniedForever:
        return LocationAccessStatus.deniedForever;

      case LocationPermission.unableToDetermine:
        return LocationAccessStatus.unavailable;
    }
  }

  // ==========================================
  // OPEN GPS SETTINGS
  // ==========================================

  Future<bool> openLocationSettings() {
    return Geolocator.openLocationSettings();
  }

  // ==========================================
  // OPEN APPLICATION SETTINGS
  // ==========================================

  Future<bool> openAppSettings() {
    return Geolocator.openAppSettings();
  }
}