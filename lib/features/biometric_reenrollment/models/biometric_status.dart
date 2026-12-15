class BiometricStatus {
  final int employeeId;
  final String employeeCode;
  final String fullName;
  final String registrationStatus;
  final int totalTemplates;
  final int embeddingDimension;
  final String? modelVersion;
  final List<String> registeredPoses;
  final bool biometricCompleted;
  final bool attendanceEnabled;

  const BiometricStatus({
    required this.employeeId,
    required this.employeeCode,
    required this.fullName,
    required this.registrationStatus,
    required this.totalTemplates,
    required this.embeddingDimension,
    required this.modelVersion,
    required this.registeredPoses,
    required this.biometricCompleted,
    required this.attendanceEnabled,
  });

  bool get isApproved =>
      registrationStatus == 'APPROVED';

  bool get isPending =>
      registrationStatus == 'PENDING_APPROVAL';

  bool get isRejected =>
      registrationStatus == 'REJECTED';

  bool get isInactive =>
      registrationStatus == 'INACTIVE';

  bool get canReset =>
      (isApproved || isPending) &&
          totalTemplates > 0;

  bool get canReenroll =>
      isPending && totalTemplates == 0;

  bool get requiresApproval =>
      isPending && biometricCompleted;

  factory BiometricStatus.fromJson(
      Map<String, dynamic> json,
      ) {
    return BiometricStatus(
      employeeId:
      (json['employeeId'] as num).toInt(),

      employeeCode:
      json['employeeCode'] as String,

      fullName:
      json['fullName'] as String,

      registrationStatus:
      json['registrationStatus'] as String,

      totalTemplates:
      (json['totalTemplates'] as num).toInt(),

      embeddingDimension:
      (json['embeddingDimension'] as num?)
          ?.toInt() ??
          0,

      modelVersion:
      json['modelVersion'] as String?,

      registeredPoses: List<String>.unmodifiable(
        (json['registeredPoses'] as List? ?? [])
            .map((value) => value.toString()),
      ),

      biometricCompleted:
      json['biometricCompleted'] == true,

      attendanceEnabled:
      json['attendanceEnabled'] == true,
    );
  }
}