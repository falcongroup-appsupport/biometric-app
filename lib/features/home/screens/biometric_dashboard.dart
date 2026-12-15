import 'package:flutter/material.dart';

import '../../authentication/models/auth_user.dart';

import '../../anti_spoofing/screens/anti_spoofing_test_screen.dart';

import '../../biometric_verification/screens/biometric_verification_screen.dart';

import '../../employee_registration/services/central_employee_service.dart';

import '../../employee_registration/screens/employee_management_screen.dart';

import '../../face_enrollment/screens/face_enrollment_screen.dart';

import '../../face_recognition/screens/face_recognition_screen.dart';

import '../../employee_registry/screens/registered_employees_screen.dart';

import '../../liveness/screens/liveness_screen.dart';

import '../../location/screens/location_test_screen.dart';

class BiometricDashboard extends StatefulWidget {

  final AuthUser currentUser;

  final Future<void> Function() onLogout;

  const BiometricDashboard({
    super.key,
    required this.currentUser,
    required this.onLogout,
  });

  @override
  State<BiometricDashboard> createState() =>
      _BiometricDashboardState();
}

class _BiometricDashboardState
    extends State<BiometricDashboard> {

  // ==========================================
  // SERVICES AND PERMISSIONS
  // ==========================================

  final CentralEmployeeService _employeeService =
  CentralEmployeeService();

  bool get _canManageEmployees =>
      widget.currentUser.isAdmin ||
          widget.currentUser.isHr;

  // ==========================================
  // STATISTICS
  // ==========================================

  int _totalEmployees = 0;

  int _rejectedEmployees = 0;

  int _pendingEmployees = 0;

  int _approvedEmployees = 0;

  int _inactiveEmployees = 0;

  bool _isLoading = false;

  bool _isNavigating = false;

  String? _errorMessage;

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    _loadStatistics();
  }

  // ==========================================
  // LOAD STATISTICS
  // ==========================================

  Future<void> _loadStatistics() async {

    if (!mounted ||
        !_canManageEmployees ||
        _isLoading) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {

      final employees =
      await _employeeService.getAllEmployees();

      if (!mounted) return;

      setState(() {

        _totalEmployees = employees.length;

        _rejectedEmployees = employees
            .where((e) => e.isRejected)
            .length;

        _pendingEmployees = employees
            .where((e) => e.isPendingApproval)
            .length;

        _approvedEmployees = employees
            .where((e) => e.isApproved)
            .length;

        _inactiveEmployees = employees
            .where((e) => e.isInactive)
            .length;

        _isLoading = false;
      });

    } catch (error) {

      if (!mounted) return;

      setState(() {

        _isLoading = false;

        _errorMessage =
        'Unable to load central statistics: $error';
      });
    }
  }

  // ==========================================
  // SCREEN NAVIGATION
  // ==========================================

  Future<void> _openScreen(
      Widget screen,
      ) async {

    if (!mounted || _isNavigating) return;

    setState(() {
      _isNavigating = true;
    });

    try {

      await Navigator.push(

        context,

        MaterialPageRoute(
          builder: (context) => screen,
        ),
      );

      if (!mounted) return;

      await _loadStatistics();

    } finally {

      if (mounted) {

        setState(() {
          _isNavigating = false;
        });
      }
    }
  }

  // ==========================================
  // MAIN UI
  // ==========================================

  @override
  Widget build(BuildContext context) {

    return Scaffold(

      appBar: AppBar(

        title: const Text(
          'Falcon Biometrics',
        ),

        actions: [

          // REFRESH BUTTON

          if (_canManageEmployees)

            IconButton(

              tooltip: 'Refresh',

              onPressed:
              _isLoading || _isNavigating
                  ? null
                  : _loadStatistics,

              icon: const Icon(
                Icons.refresh,
              ),
            ),

          // LOGOUT BUTTON

          IconButton(

            tooltip: 'Logout',

            onPressed: _isNavigating
                ? null
                : () async {

              await widget.onLogout();
            },

            icon: const Icon(
              Icons.logout,
            ),
          ),
        ],
      ),

      body: SafeArea(

        child: SingleChildScrollView(

          padding: const EdgeInsets.all(16),

          child: Column(

            crossAxisAlignment:
            CrossAxisAlignment.stretch,

            children: [

              // HEADER

              _buildHeader(),

              const SizedBox(height: 20),

              // ==================================
              // ATTENDANCE MODULE
              // ==================================

              const Text(

                'Attendance',

                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              _buildModule(

                title: 'Check-In / Check-Out',

                description:
                'Record attendance using face '
                    'verification and GPS location',

                icon: Icons.access_time,

                color: const Color(0xFF15803D),

                onTap: () => _openScreen(

                  const BiometricVerificationScreen(),
                ),
              ),

              const SizedBox(height: 20),

              // ==================================
              // EMPLOYEE STATISTICS
              // ==================================

              if (_canManageEmployees) ...[

                const Text(

                  'Employee Statistics',

                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 12),

                _buildStatistics(),

                const SizedBox(height: 24),
              ],

              // ==================================
              // EMPLOYEE MODULES
              // ==================================

              const Text(

                'Employee Modules',

                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              // EMPLOYEE REGISTRATION

              _buildModule(

                title: 'Employee Registration',

                description:
                'Register employee details and face',

                icon: Icons.face_retouching_natural,

                color: Colors.blue,

                onTap: () => _openScreen(

                  const FaceEnrollmentScreen(),
                ),
              ),

              // EMPLOYEE MANAGEMENT

              if (_canManageEmployees)

                _buildModule(

                  title: 'Employee Management',

                  description:
                  'View employee registrations '
                      'and approval status',

                  icon: Icons.groups,

                  color: Colors.green,

                  onTap: () => _openScreen(

                    EmployeeManagementScreen(

                      currentUser:
                      widget.currentUser,
                    ),
                  ),
                ),

              // HR APPROVAL PLACEHOLDER

              if (_canManageEmployees)

                _buildModule(

                  title: 'HR Approval',

                  description:
                  'Requires central backend connection',

                  icon: Icons.verified_user,

                  color: Colors.orange,

                  onTap: null,
                ),

              const SizedBox(height: 20),

              // ==================================
              // DEVELOPMENT TOOLS
              // ==================================

              const Text(

                'Development Tools',

                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              // GPS LOCATION TEST

              _buildModule(

                title: 'GPS Location Test',

                description:
                'Test GPS coordinates, accuracy '
                    'and mock location detection',

                icon: Icons.location_on_outlined,

                color: Colors.teal,

                onTap: () => _openScreen(

                  const LocationTestScreen(),
                ),
              ),

              // FACE RECOGNITION

              _buildModule(

                title: 'Face Recognition',

                description:
                'Test existing biometric recognition',

                icon: Icons.fingerprint,

                color: Colors.purple,

                onTap: () => _openScreen(

                  const FaceRecognitionScreen(),
                ),
              ),

              // ANTI-SPOOFING TEST

              _buildModule(

                title: 'Anti-Spoofing Test',

                description:
                'Test real and fake face detection',

                icon: Icons.shield_outlined,

                color: Colors.teal,

                onTap: () => _openScreen(

                  const AntiSpoofingTestScreen(),
                ),
              ),

              // LIVENESS VERIFICATION

              _buildModule(

                title: 'Liveness Verification',

                description:
                'Blink and head movement verification',

                icon: Icons.shield_outlined,

                color: Colors.indigo,

                onTap: () => _openScreen(

                  const LivenessScreen(),
                ),
              ),

              // LEGACY BIOMETRIC TEMPLATES

              _buildModule(

                title: 'Legacy Biometric Templates',

                description:
                'Manage previous test registrations',

                icon: Icons.storage,

                color: Colors.blueGrey,

                onTap: () => _openScreen(

                  const RegisteredEmployeesScreen(),
                ),
              ),

              const SizedBox(height: 24),

              // ==================================
              // FOOTER
              // ==================================

              const Text(

                'FALCON GROUP',

                textAlign: TextAlign.center,

                style: TextStyle(

                  fontWeight: FontWeight.bold,

                  color: Colors.grey,
                ),
              ),

              const SizedBox(height: 6),

              const Text(

                'Falcon Biometrics\n'
                    'Employee Attendance System - Pilot',

                textAlign: TextAlign.center,

                style: TextStyle(

                  color: Colors.grey,

                  fontSize: 12,
                ),
              ),

              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // HEADER
  // ==========================================

  Widget _buildHeader() {

    return Container(

      padding: const EdgeInsets.all(24),

      decoration: BoxDecoration(

        color: const Color(0xFF0F172A),

        borderRadius:
        BorderRadius.circular(20),
      ),

      child: const Column(

        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [

          Icon(

            Icons.fingerprint,

            color: Colors.white,

            size: 48,
          ),

          SizedBox(height: 15),

          Text(

            'FALCON BIOMETRICS',

            style: TextStyle(

              color: Colors.white,

              fontSize: 23,

              fontWeight: FontWeight.bold,
            ),
          ),

          SizedBox(height: 8),

          Text(

            'Employee Attendance System',

            style: TextStyle(

              color: Colors.white70,

              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // EMPLOYEE STATISTICS
  // ==========================================

  Widget _buildStatistics() {

    if (_isLoading) {

      return const Center(

        child: CircularProgressIndicator(),
      );
    }

    if (_errorMessage != null) {

      return Card(

        child: Column(

          children: [

            Padding(

              padding: const EdgeInsets.all(16),

              child: Text(
                _errorMessage!,
              ),
            ),

            TextButton(

              onPressed: _loadStatistics,

              child: const Text(
                'RETRY',
              ),
            ),
          ],
        ),
      );
    }

    return Column(

      children: [

        // TOTAL AND REJECTED

        Row(

          children: [

            Expanded(

              child: _statistic(

                'Total Central Registrations',

                _totalEmployees,

                Icons.groups,

                Colors.blue,
              ),
            ),

            const SizedBox(width: 10),

            Expanded(

              child: _statistic(

                'Rejected Employees',

                _rejectedEmployees,

                Icons.cancel_outlined,

                Colors.red,
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        // PENDING AND APPROVED

        Row(

          children: [

            Expanded(

              child: _statistic(

                'Pending Approval',

                _pendingEmployees,

                Icons.pending_actions,

                Colors.orange,
              ),
            ),

            const SizedBox(width: 10),

            Expanded(

              child: _statistic(

                'Approved Employees',

                _approvedEmployees,

                Icons.verified_user,

                Colors.green,
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        // INACTIVE EMPLOYEES

        SizedBox(

          width: double.infinity,

          child: _statistic(

            'Inactive Employees',

            _inactiveEmployees,

            Icons.person_off_outlined,

            Colors.grey,
          ),
        ),
      ],
    );
  }

  // ==========================================
  // STATISTIC CARD
  // ==========================================

  Widget _statistic(

      String label,

      int count,

      IconData icon,

      Color color,

      ) {

    return Card(

      child: Padding(

        padding: const EdgeInsets.all(16),

        child: Column(

          children: [

            Icon(

              icon,

              size: 32,

              color: color,
            ),

            const SizedBox(height: 8),

            Text(

              '$count',

              style: TextStyle(

                fontSize: 28,

                fontWeight: FontWeight.bold,

                color: color,
              ),
            ),

            Text(

              label,

              textAlign: TextAlign.center,

              style: const TextStyle(

                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // MODULE CARD
  // ==========================================

  Widget _buildModule({

    required String title,

    required String description,

    required IconData icon,

    required Color color,

    required VoidCallback? onTap,

  }) {

    return Card(

      margin: const EdgeInsets.only(
        bottom: 12,
      ),

      child: ListTile(

        enabled:
        onTap != null && !_isNavigating,

        contentPadding:
        const EdgeInsets.all(16),

        leading: Container(

          width: 52,

          height: 52,

          decoration: BoxDecoration(

            color: color.withAlpha(30),

            borderRadius:
            BorderRadius.circular(12),
          ),

          child: Icon(

            icon,

            color: color,

            size: 30,
          ),
        ),

        title: Text(

          title,

          style: const TextStyle(

            fontWeight: FontWeight.bold,

            fontSize: 16,
          ),
        ),

        subtitle: Padding(

          padding: const EdgeInsets.only(
            top: 6,
          ),

          child: Text(
            description,
          ),
        ),

        trailing: Icon(

          onTap == null
              ? Icons.lock_outline
              : Icons.chevron_right,
        ),

        onTap:
        _isNavigating ? null : onTap,
      ),
    );
  }
}