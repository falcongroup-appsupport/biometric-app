
class AuthUser {

  final int userId;

  final String username;

  final String fullName;

  final String role;

  final int? employeeId;

  final String? employeeCode;


  const AuthUser({
    required this.userId,
    required this.username,
    required this.fullName,
    required this.role,
    this.employeeId,
    this.employeeCode,
  });


  // ROLE VALIDATION

  bool get isAdmin => role == 'ADMIN';

  bool get isHr => role == 'HR';

  bool get isEmployee => role == 'EMPLOYEE';


  // JSON TO MODEL

  factory AuthUser.fromJson(
      Map<String, dynamic> json,
      ) {
    return AuthUser(

      userId: (json['userId'] ?? json['id']) as int,

      username: json['username'] as String,

      fullName: json['fullName'] as String,

      role: json['role'] as String,

      employeeId: json['employeeId'] as int?,

      employeeCode: json['employeeCode'] as String?,
    );
  }


  // MODEL TO JSON

  Map<String, dynamic> toJson() {
    return {

      'userId': userId,

      'username': username,

      'fullName': fullName,

      'role': role,

      'employeeId': employeeId,

      'employeeCode': employeeCode,
    };
  }
}
