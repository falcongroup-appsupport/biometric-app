import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';

import '../models/auth_user.dart';
import '../services/auth_service.dart';

import '../../home/screens/biometric_dashboard.dart';

import '../../biometric_verification/screens/biometric_verification_screen.dart';

import 'login_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {

  final AuthService _authService = AuthService();

  AuthUser? _currentUser;

  bool _isLoading = true;

  String? _errorMessage;

  int _sessionGeneration = 0;

  // ==========================================
  // INITIALIZE SESSION
  // ==========================================

  @override
  void initState() {
    super.initState();

    ApiClient.instance.sessionExpired
        .addListener(_handleSessionExpired);

    _restoreSession();
  }

  // ==========================================
  // RESTORE SAVED SESSION
  // ==========================================

  Future<void> _restoreSession() async {

    final generation = ++_sessionGeneration;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {

      final user = await _authService.restoreSession();

      if (!mounted ||
          generation != _sessionGeneration) {
        return;
      }

      setState(() {
        _currentUser = user;
      });

    } catch (_) {

      if (!mounted ||
          generation != _sessionGeneration) {
        return;
      }

      setState(() {
        _currentUser = null;

        _errorMessage =
        'Unable to verify your session. '
            'Please check your internet connection.';
      });

    } finally {

      if (mounted &&
          generation == _sessionGeneration) {

        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ==========================================
  // LOGIN SUCCESS
  // ==========================================

  void _onLoginSuccess(AuthUser user) {

    if (!mounted) return;

    _sessionGeneration++;

    setState(() {
      _currentUser = user;
      _errorMessage = null;
      _isLoading = false;
    });
  }

  // ==========================================
  // SESSION EXPIRED
  // ==========================================

  void _handleSessionExpired() {

    if (!mounted) return;

    _sessionGeneration++;

    Navigator.of(context).popUntil(
          (route) => route.isFirst,
    );

    setState(() {
      _currentUser = null;
      _isLoading = false;
      _errorMessage = null;
    });
  }

  // ==========================================
  // LOGOUT
  // ==========================================

  Future<void> _logout() async {

    try {

      await _authService.logout();

      if (!mounted) return;

      _handleSessionExpired();

    } catch (_) {

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to clear session. Please retry.',
          ),
        ),
      );
    }
  }

  // ==========================================
  // LOADING SCREEN
  // ==========================================

  Widget _buildLoadingScreen() {

    return const Scaffold(

      backgroundColor: Color(0xFFF1F5F9),

      body: Center(

        child: Column(

          mainAxisSize: MainAxisSize.min,

          children: [

            Icon(
              Icons.face_retouching_natural,
              size: 72,
              color: Color(0xFF0F172A),
            ),

            SizedBox(height: 24),

            Text(
              'Falcon Biometrics',

              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),

            SizedBox(height: 30),

            CircularProgressIndicator(
              color: Color(0xFF0F172A),
            ),

            SizedBox(height: 16),

            Text('Please wait...'),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // CONNECTION ERROR SCREEN
  // ==========================================

  Widget _buildErrorScreen() {

    return Scaffold(

      backgroundColor: Colors.white,

      body: SafeArea(

        child: Center(

          child: Padding(

            padding: const EdgeInsets.all(24),

            child: Column(

              mainAxisSize: MainAxisSize.min,

              children: [

                const Icon(
                  Icons.cloud_off,
                  size: 64,
                  color: Colors.blueGrey,
                ),

                const SizedBox(height: 20),

                const Text(
                  'Connection unavailable',

                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  _errorMessage ??
                      'Unable to connect to the server.',

                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 24),

                ElevatedButton.icon(

                  onPressed: _restoreSession,

                  icon: const Icon(Icons.refresh),

                  label: const Text('RETRY'),

                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                    const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(160, 50),
                  ),
                ),

                const SizedBox(height: 10),

                TextButton(
                  onPressed: _logout,
                  child: const Text('Return to login'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // REMOVE SESSION LISTENER
  // ==========================================

  @override
  void dispose() {

    _sessionGeneration++;

    ApiClient.instance.sessionExpired
        .removeListener(_handleSessionExpired);

    super.dispose();
  }

  // ==========================================
  // SELECT APPLICATION SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {

    // LOADING

    if (_isLoading) {
      return _buildLoadingScreen();
    }

    // CONNECTION ERROR

    if (_errorMessage != null) {
      return _buildErrorScreen();
    }

    // LOGIN REQUIRED

    final user = _currentUser;

    if (user == null) {

      return LoginScreen(
        onLoginSuccess: _onLoginSuccess,
      );
    }

    // EMPLOYEE
    // OPEN ATTENDANCE CAMERA DIRECTLY

    if (user.isEmployee) {

      return const BiometricVerificationScreen();
    }

    // HR AND ADMIN
    // OPEN MANAGEMENT DASHBOARD

    if (user.isHr || user.isAdmin) {

      return BiometricDashboard(
        currentUser: user,
        onLogout: _logout,
      );
    }

    // UNSUPPORTED ROLE

    return Scaffold(

      body: Center(

        child: Padding(

          padding: const EdgeInsets.all(24),

          child: Column(

            mainAxisSize: MainAxisSize.min,

            children: [

              const Icon(
                Icons.lock_outline,
                size: 64,
                color: Colors.red,
              ),

              const SizedBox(height: 20),

              const Text(
                'Access denied. '
                    'Please contact the IT Team.',

                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 20),

              ElevatedButton(
                onPressed: _logout,
                child: const Text('RETURN TO LOGIN'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}