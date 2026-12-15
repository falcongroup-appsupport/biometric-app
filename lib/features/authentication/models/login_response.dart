import 'auth_user.dart';

class LoginResponse {

  final String accessToken;

  final String tokenType;

  final int expiresIn;

  final AuthUser user;


  const LoginResponse({
    required this.accessToken,
    required this.tokenType,
    required this.expiresIn,
    required this.user,
  });


  factory LoginResponse.fromJson(
      Map<String, dynamic> json,
      ) {
    return LoginResponse(

      accessToken: json['accessToken'] as String,

      tokenType: json['tokenType'] as String,

      expiresIn: json['expiresIn'] as int,

      user: AuthUser.fromJson(json),
    );
  }
}