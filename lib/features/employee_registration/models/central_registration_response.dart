
class CentralRegistrationResponse {

  final int employeeId;

  final String registrationId;

  final String employeeCode;

  final String fullName;

  final String registrationStatus;

  final int? companyId;

  final int? departmentId;

  final int totalTemplates;

  final int embeddingDimension;

  final String modelVersion;

  final List<String> registeredPoses;

  final bool biometricCompleted;

  final bool attendanceEnabled;

  final DateTime registeredAt;


  CentralRegistrationResponse({
    required this.employeeId,
    required this.registrationId,
    required this.employeeCode,
    required this.fullName,
    required this.registrationStatus,
    this.companyId,
    this.departmentId,
    required this.totalTemplates,
    required this.embeddingDimension,
    required this.modelVersion,
    required List<String> registeredPoses,
    required this.biometricCompleted,
    required this.attendanceEnabled,
    required this.registeredAt,
  }) : registeredPoses =
  List.unmodifiable(registeredPoses);


  // ==========================================
  // REGISTRATION STATUS
  // ==========================================

  bool get isPendingApproval =>
      registrationStatus == 'PENDING_APPROVAL';

  bool get isApproved =>
      registrationStatus == 'APPROVED';

  bool get isRejected =>
      registrationStatus == 'REJECTED';

  bool get isInactive =>
      registrationStatus == 'INACTIVE';

  int get totalFeatures =>
      totalTemplates * embeddingDimension;


  // ==========================================
  // JSON TO MODEL
  // ==========================================

  factory CentralRegistrationResponse.fromJson(
      Map<String, dynamic> json,
      ) {

    return CentralRegistrationResponse(

      employeeId:
      json['employeeId'] as int,

      registrationId:
      json['registrationId'] as String,

      employeeCode:
      json['employeeCode'] as String,

      fullName:
      json['fullName'] as String,

      registrationStatus:
      json['registrationStatus'] as String,

      companyId:
      json['companyId'] as int?,

      departmentId:
      json['departmentId'] as int?,

      totalTemplates:
      json['totalTemplates'] as int,

      embeddingDimension:
      json['embeddingDimension'] as int,

      modelVersion:
      json['modelVersion'] as String,

      registeredPoses:
      List<String>.from(
        json['registeredPoses'] as List,
      ),

      biometricCompleted:
      json['biometricCompleted'] as bool,

      attendanceEnabled:
      json['attendanceEnabled'] as bool,

      registeredAt:
      DateTime.parse(
        json['registeredAt'] as String,
      ),
    );
  }
}
