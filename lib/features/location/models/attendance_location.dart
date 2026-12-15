class AttendanceLocation {
  final double latitude;

  final double longitude;

  final double accuracy;

  final double altitude;

  final bool isMocked;

  final DateTime capturedAt;

  final String? address;

  const AttendanceLocation({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.altitude,
    required this.isMocked,
    required this.capturedAt,
    this.address,
  });

  // ==========================================
  // LOCATION AGE
  // ==========================================

  Duration get locationAge {
    return DateTime.now().toUtc().difference(
      capturedAt.toUtc(),
    );
  }

  // ==========================================
  // COORDINATE DISPLAY
  // ==========================================

  String get latitudeDisplay =>
      latitude.toStringAsFixed(6);

  String get longitudeDisplay =>
      longitude.toStringAsFixed(6);

  String get accuracyDisplay =>
      '${accuracy.toStringAsFixed(2)} m';

  String get altitudeDisplay =>
      '${altitude.toStringAsFixed(2)} m';

  // ==========================================
  // GOOGLE MAPS URL
  // ==========================================

  String get mapUrl =>
      'https://www.google.com/maps/search/'
          '?api=1&query=$latitude,$longitude';

  // ==========================================
  // COPY WITH ADDRESS
  // ==========================================

  AttendanceLocation withAddress(String? value) {
    return AttendanceLocation(
      latitude: latitude,
      longitude: longitude,
      accuracy: accuracy,
      altitude: altitude,
      isMocked: isMocked,
      capturedAt: capturedAt,
      address: value,
    );
  }

  // ==========================================
  // CONVERT TO BACKEND JSON
  // ==========================================

  Map<String, dynamic> toJson() {
    return {
      'latitude': latitude,
      'longitude': longitude,
      'accuracy': accuracy,
      'altitude': altitude,
      'isMocked': isMocked,
      'capturedAt':
      capturedAt.toUtc().toIso8601String(),
      'address': address,
    };
  }

  // ==========================================
  // CREATE FROM JSON
  // ==========================================

  factory AttendanceLocation.fromJson(
      Map<String, dynamic> json,
      ) {
    return AttendanceLocation(
      latitude:
      (json['latitude'] as num).toDouble(),

      longitude:
      (json['longitude'] as num).toDouble(),

      accuracy:
      (json['accuracy'] as num).toDouble(),

      altitude:
      (json['altitude'] as num).toDouble(),

      isMocked:
      json['isMocked'] as bool,

      capturedAt:
      DateTime.parse(
        json['capturedAt'] as String,
      ).toUtc(),

      address:
      json['address'] as String?,
    );
  }
}