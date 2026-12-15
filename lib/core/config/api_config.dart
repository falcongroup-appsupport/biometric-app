class ApiConfig {
  ApiConfig._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://falconlabdubai.dyndns.org:8094',
  );

  static const Duration connectTimeout =
  Duration(seconds: 15);

  static const Duration receiveTimeout =
  Duration(seconds: 30);

  // Authentication APIs

  static const String login =
      '/api/auth/login';

  static const String currentUser =
      '/api/auth/me';

  // Health API

  static const String health =
      '/api/health';

  // Employee registration API

  static const String employeeRegistration =
      '/api/registrations/employee';
  static const String employees =
      '/api/employees';

  static const String pendingEmployees =
      '/api/employees/pending';

  static const String approvedEmployees =
      '/api/employees/approved';

  static const String employeeSearch =
      '/api/employees/search';

  static const String employeeStatus =
      '/api/employees/status';

  static const String faceRecognition =
      '/api/biometrics/recognize';
  static const String attendanceRecord =
      '/api/attendance/record';
  static String biometricStatus(int employeeId) {
    return '/api/biometrics/employees/$employeeId/status';
  }

  static String biometricReset(int employeeId) {
    return '/api/biometrics/employees/$employeeId/reset';
  }

  static String biometricReenrollment(int employeeId) {
    return '/api/biometrics/employees/$employeeId/register';
  }

  static String biometricResetHistory(int employeeId) {
    return '/api/biometrics/employees/$employeeId/reset-history';



  }

}