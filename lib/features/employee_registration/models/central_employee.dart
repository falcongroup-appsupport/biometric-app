
class CentralEmployee {

  final int id;
  final String registrationId;
  final String employeeCode;
  final String fullName;

  final int? companyId;
  final String? companyName;

  final int? departmentId;
  final String? departmentName;

  final String? designation;

  final String registrationStatus;
  final String? rejectionReason;

  final bool attendanceEnabled;

  final DateTime registeredAt;
  final DateTime? approvedAt;
  final DateTime updatedAt;

  const CentralEmployee({
    required this.id,
    required this.registrationId,
    required this.employeeCode,
    required this.fullName,
    this.companyId,
    this.companyName,
    this.departmentId,
    this.departmentName,
    this.designation,
    required this.registrationStatus,
    this.rejectionReason,
    required this.attendanceEnabled,
    required this.registeredAt,
    this.approvedAt,
    required this.updatedAt,
  });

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

  String get statusLabel {

    switch (registrationStatus) {

      case 'PENDING_APPROVAL':
        return 'Pending Approval';

      case 'APPROVED':
        return 'Approved';

      case 'REJECTED':
        return 'Rejected';

      case 'INACTIVE':
        return 'Inactive';

      default:
        return registrationStatus;
    }
  }

  String get displayCompany =>
      companyName ?? 'Not assigned';

  String get displayDepartment =>
      departmentName ?? 'Not assigned';

  String get displayDesignation =>
      designation ?? 'Not assigned';

  // ==========================================
  // JSON TO EMPLOYEE
  // ==========================================

  factory CentralEmployee.fromJson(
      Map<String, dynamic> json,
      ) {

    return CentralEmployee(

      id: json['id'] as int,

      registrationId:
      json['registrationId'] as String,

      employeeCode:
      json['employeeCode'] as String,

      fullName:
      json['fullName'] as String,

      companyId:
      json['companyId'] as int?,

      companyName:
      json['companyName'] as String?,

      departmentId:
      json['departmentId'] as int?,

      departmentName:
      json['departmentName'] as String?,

      designation:
      json['designation'] as String?,

      registrationStatus:
      json['registrationStatus'] as String,

      rejectionReason:
      json['rejectionReason'] as String?,

      attendanceEnabled:
      json['attendanceEnabled'] as bool,

      registeredAt:
      DateTime.parse(
        json['registeredAt'] as String,
      ),

      approvedAt:
      json['approvedAt'] == null
          ? null
          : DateTime.parse(
        json['approvedAt'] as String,
      ),

      updatedAt:
      DateTime.parse(
        json['updatedAt'] as String,
      ),
    );
  }
}
