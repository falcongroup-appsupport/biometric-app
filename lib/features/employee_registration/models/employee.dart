import 'registration_status.dart';

class Employee {
  final int? id;

  final String registrationId;

  final String? employeeCode;

  final String fullName;

  final String? mobileNumber;

  final int? companyId;

  final String? companyName;

  final int? departmentId;

  final String? departmentName;

  final String? designation;

  final RegistrationStatus registrationStatus;

  final int totalTemplates;

  final DateTime registeredAt;

  final DateTime? approvedAt;

  final int? registeredBy;

  final int? approvedBy;

  final String? rejectionReason;

  final bool isSynchronized;

  const Employee({
    this.id,
    required this.registrationId,
    this.employeeCode,
    required this.fullName,
    this.mobileNumber,
    this.companyId,
    this.companyName,
    this.departmentId,
    this.departmentName,
    this.designation,
    required this.registrationStatus,
    required this.totalTemplates,
    required this.registeredAt,
    this.approvedAt,
    this.registeredBy,
    this.approvedBy,
    this.rejectionReason,
    this.isSynchronized = false,
  });

  // ==========================================
  // BUSINESS LOGIC
  // ==========================================

  bool get hasCompleteBiometrics => totalTemplates == 3;

  bool get hasCompany => companyId != null;

  bool get hasDepartment => departmentId != null;

  bool get isApproved => registrationStatus == RegistrationStatus.approved;

  bool get isPending =>
      registrationStatus == RegistrationStatus.pendingApproval;

  bool get attendanceEligible =>
      isApproved &&
      hasCompany &&
      hasDepartment &&
      hasCompleteBiometrics &&
      isSynchronized &&
      id != null &&
      employeeCode != null &&
      approvedAt != null &&
      approvedBy != null;

  String get displayEmployeeCode => employeeCode ?? 'Awaiting employee number';

  // ==========================================
  // CONVERT TO JSON
  // ==========================================

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'registrationId': registrationId,
      'employeeCode': employeeCode,
      'fullName': fullName,
      'mobileNumber': mobileNumber,
      'companyId': companyId,
      'companyName': companyName,
      'departmentId': departmentId,
      'departmentName': departmentName,
      'designation': designation,
      'registrationStatus': registrationStatus.apiValue,
      'totalTemplates': totalTemplates,
      'registeredAt': registeredAt.toUtc().toIso8601String(),
      'approvedAt': approvedAt?.toUtc().toIso8601String(),
      'registeredBy': registeredBy,
      'approvedBy': approvedBy,
      'rejectionReason': rejectionReason,
      'isSynchronized': isSynchronized,
    };
  }

  // ==========================================
  // CONVERT FROM JSON
  // ==========================================

  factory Employee.fromJson(Map<String, dynamic> json) {
    return Employee(
      id: json['id'] as int?,

      registrationId: json['registrationId'] as String,

      employeeCode: json['employeeCode'] as String?,

      fullName: json['fullName'] as String,

      mobileNumber: json['mobileNumber'] as String?,

      companyId: json['companyId'] as int?,

      companyName: json['companyName'] as String?,

      departmentId: json['departmentId'] as int?,

      departmentName: json['departmentName'] as String?,

      designation: json['designation'] as String?,

      registrationStatus: registrationStatusFromJson(
        json['registrationStatus'] as String,
      ),

      totalTemplates: json['totalTemplates'] as int,

      registeredAt: DateTime.parse(json['registeredAt'] as String),

      approvedAt: json['approvedAt'] == null
          ? null
          : DateTime.parse(json['approvedAt'] as String),

      registeredBy: json['registeredBy'] as int?,

      approvedBy: json['approvedBy'] as int?,

      rejectionReason: json['rejectionReason'] as String?,

      isSynchronized: json['isSynchronized'] as bool? ?? false,
    );
  }
}
