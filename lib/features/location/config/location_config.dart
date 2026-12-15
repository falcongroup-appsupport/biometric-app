class LocationConfig {
  LocationConfig._();

  static const double maximumAccuracyMeters = 50.0;

  static const Duration maximumLocationAge =
  Duration(seconds: 30);

  static const Duration locationTimeout =
  Duration(seconds: 20);

  static const Duration addressLookupTimeout =
  Duration(seconds: 5);

  static const Duration maximumFutureClockSkew =
  Duration(seconds: 120);

  static const bool rejectMockLocation = true;

  static const bool enableAddressLookup = true;
}
