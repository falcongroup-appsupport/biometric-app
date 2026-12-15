
import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';

import '../models/auth_user.dart';
import '../services/auth_service.dart';

class LoginScreen extends StatefulWidget {

  final ValueChanged<AuthUser> onLoginSuccess;

  const LoginScreen({
    super.key,
    required this.onLoginSuccess,
  });

  @override
  State<LoginScreen> createState() =>
      _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {

  final AuthService _authService = AuthService();

  final GlobalKey<FormState> _formKey =
  GlobalKey<FormState>();

  final TextEditingController _usernameController =
  TextEditingController();

  final TextEditingController _passwordController =
  TextEditingController();

  bool _isLoading = false;

  bool _hidePassword = true;

  String? _errorMessage;


  // =====================================================
  // LOGIN FUNCTION
  // =====================================================

  Future<void> _login() async {

    if (_isLoading) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {

      final AuthUser user = await _authService.login(

        username: _usernameController.text.trim(),

        password: _passwordController.text,
      );

      if (!mounted) return;

      _passwordController.clear();

      widget.onLoginSuccess(user);

    } on ApiException catch (error) {

      if (!mounted) return;

      setState(() {
        _errorMessage = error.message;
      });

    } catch (_) {

      if (!mounted) return;

      setState(() {
        _errorMessage =
        'Unable to sign in. Please try again.';
      });

    } finally {

      if (mounted) {

        setState(() {
          _isLoading = false;
        });
      }
    }
  }


  // =====================================================
  // INPUT FIELD DESIGN
  // =====================================================

  InputDecoration _inputDecoration({

    required String label,

    required IconData icon,

    Widget? suffixIcon,

  }) {

    return InputDecoration(

      labelText: label,

      prefixIcon: Icon(icon),

      suffixIcon: suffixIcon,

      filled: true,

      fillColor: Colors.white,

      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 18,
      ),

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),

      enabledBorder: OutlineInputBorder(

        borderRadius: BorderRadius.circular(12),

        borderSide: const BorderSide(
          color: Color(0xFFCBD5E1),
        ),
      ),

      focusedBorder: OutlineInputBorder(

        borderRadius: BorderRadius.circular(12),

        borderSide: const BorderSide(
          color: Color(0xFF2563EB),
          width: 1.5,
        ),
      ),
    );
  }


  // =====================================================
  // HEADER
  // =====================================================

  Widget _buildHeader() {

    return Column(

      children: [

        Container(

          width: 82,
          height: 82,

          decoration: BoxDecoration(

            color: const Color(0xFF0F172A),

            borderRadius: BorderRadius.circular(22),
          ),

          child: const Icon(

            Icons.face_retouching_natural,

            size: 46,

            color: Colors.white,
          ),
        ),

        const SizedBox(height: 20),

        const Text(

          'Falcon Biometrics',

          textAlign: TextAlign.center,

          style: TextStyle(

            fontSize: 28,

            fontWeight: FontWeight.bold,

            color: Color(0xFF0F172A),
          ),
        ),

        const SizedBox(height: 8),

        const Text(

          'Employee Attendance System',

          textAlign: TextAlign.center,

          style: TextStyle(

            fontSize: 14,

            color: Colors.blueGrey,
          ),
        ),
      ],
    );
  }


  // =====================================================
  // ERROR MESSAGE
  // =====================================================

  Widget _buildErrorMessage() {

    if (_errorMessage == null) {
      return const SizedBox.shrink();
    }

    return Container(

      margin: const EdgeInsets.only(top: 16),

      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(

        color: Colors.red.shade50,

        borderRadius: BorderRadius.circular(10),

        border: Border.all(
          color: Colors.red.shade200,
        ),
      ),

      child: Row(

        children: [

          const Icon(
            Icons.error_outline,
            color: Colors.red,
          ),

          const SizedBox(width: 10),

          Expanded(

            child: Text(

              _errorMessage!,

              style: const TextStyle(
                color: Colors.red,
              ),
            ),
          ),
        ],
      ),
    );
  }


  // =====================================================
  // LOGIN BUTTON
  // =====================================================

  Widget _buildLoginButton() {

    return SizedBox(

      height: 54,

      child: ElevatedButton(

        onPressed: _isLoading ? null : _login,

        style: ElevatedButton.styleFrom(

          backgroundColor: const Color(0xFF0F172A),

          foregroundColor: Colors.white,

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),

        child: _isLoading

            ? const SizedBox(

          width: 23,
          height: 23,

          child: CircularProgressIndicator(

            strokeWidth: 2,

            color: Colors.white,
          ),
        )

            : const Text(

          'Sign In',

          style: TextStyle(

            fontSize: 16,

            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }


  // =====================================================
  // FOOTER
  // =====================================================

  Widget _buildFooter() {

    return const Column(

      children: [

        Text(

          'Falcon Group of Companies',

          textAlign: TextAlign.center,

          style: TextStyle(

            fontWeight: FontWeight.w600,

            color: Colors.blueGrey,
          ),
        ),

        SizedBox(height: 6),

        Text(

          'Authorized personnel only',

          textAlign: TextAlign.center,

          style: TextStyle(

            fontSize: 12,

            color: Colors.blueGrey,
          ),
        ),
      ],
    );
  }


  // =====================================================
  // DISPOSE CONTROLLERS
  // =====================================================

  @override
  void dispose() {

    _usernameController.dispose();

    _passwordController.dispose();

    super.dispose();
  }


  // =====================================================
  // MAIN SCREEN
  // =====================================================

  @override
  Widget build(BuildContext context) {

    return Scaffold(

      backgroundColor: const Color(0xFFF1F5F9),

      body: SafeArea(

        child: Center(

          child: SingleChildScrollView(

            padding: const EdgeInsets.all(24),

            child: ConstrainedBox(

              constraints: const BoxConstraints(
                maxWidth: 420,
              ),

              child: Form(

                key: _formKey,

                child: Column(

                  crossAxisAlignment:
                  CrossAxisAlignment.stretch,

                  children: [

                    _buildHeader(),

                    const SizedBox(height: 40),

                    const Text(

                      'Welcome back',

                      style: TextStyle(

                        fontSize: 24,

                        fontWeight: FontWeight.bold,

                        color: Color(0xFF0F172A),
                      ),
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'Sign in with your employee account.',
                    ),

                    const SizedBox(height: 24),


                    // USERNAME

                    TextFormField(

                      controller: _usernameController,

                      enabled: !_isLoading,

                      autocorrect: false,

                      enableSuggestions: false,

                      autofillHints: const [
                        AutofillHints.username,
                      ],

                      textInputAction:
                      TextInputAction.next,

                      decoration: _inputDecoration(

                        label: 'Username',

                        icon: Icons.person_outline,
                      ),

                      validator: (value) {

                        if (value == null ||
                            value.trim().isEmpty) {

                          return 'Enter your username';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 16),


                    // PASSWORD

                    TextFormField(

                      controller: _passwordController,

                      enabled: !_isLoading,

                      obscureText: _hidePassword,

                      autocorrect: false,

                      enableSuggestions: false,

                      autofillHints: const [
                        AutofillHints.password,
                      ],

                      textInputAction:
                      TextInputAction.done,

                      onFieldSubmitted: (_) => _login(),

                      decoration: _inputDecoration(

                        label: 'Password',

                        icon: Icons.lock_outline,

                        suffixIcon: IconButton(

                          icon: Icon(

                            _hidePassword

                                ? Icons.visibility_off

                                : Icons.visibility,
                          ),

                          onPressed: () {

                            setState(() {

                              _hidePassword =
                              !_hidePassword;
                            });
                          },
                        ),
                      ),

                      validator: (value) {

                        if (value == null ||
                            value.isEmpty) {

                          return 'Enter your password';
                        }

                        return null;
                      },
                    ),

                    _buildErrorMessage(),

                    const SizedBox(height: 24),

                    _buildLoginButton(),

                    const SizedBox(height: 40),

                    _buildFooter(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
