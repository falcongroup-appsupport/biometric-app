import 'package:flutter/material.dart';

import '../../authentication/models/auth_user.dart';

import '../../biometric_reenrollment/screens/biometric_reenrollment_screen.dart';

import '../models/central_employee.dart';
import '../services/central_employee_service.dart';

class EmployeeManagementScreen extends StatefulWidget {
  final AuthUser currentUser;

  const EmployeeManagementScreen({
    super.key,
    required this.currentUser,
  });

  @override
  State<EmployeeManagementScreen> createState() =>
      _EmployeeManagementScreenState();
}

class _EmployeeManagementScreenState
    extends State<EmployeeManagementScreen> {

  final CentralEmployeeService _employeeService =
  CentralEmployeeService();

  final TextEditingController _searchController =
  TextEditingController();

  List<CentralEmployee> _employees = [];

  bool _isLoading = true;
  bool _isNavigating = false;

  String? _errorMessage;

  String _selectedStatus = 'ALL';

  String _searchKeyword = '';

  // ==========================================
  // ROLE PERMISSIONS
  // ==========================================

  bool get _canViewEmployees =>
      widget.currentUser.isAdmin ||
          widget.currentUser.isHr;

  bool get _canManageBiometrics =>
      widget.currentUser.isHr;

  // ==========================================
  // EMPLOYEE STATISTICS
  // ==========================================

  int get _totalEmployees =>
      _employees.length;

  int get _approvedEmployees =>
      _employees.where(
            (employee) => employee.isApproved,
      ).length;

  int get _pendingEmployees =>
      _employees.where(
            (employee) => employee.isPendingApproval,
      ).length;

  int get _rejectedEmployees =>
      _employees.where(
            (employee) => employee.isRejected,
      ).length;

  int get _inactiveEmployees =>
      _employees.where(
            (employee) => employee.isInactive,
      ).length;

  // ==========================================
  // SEARCH AND FILTER
  // ==========================================

  List<CentralEmployee> get _filteredEmployees {
    final keyword =
    _searchKeyword.trim().toLowerCase();

    final result = _employees.where((employee) {

      final matchesStatus =
          _selectedStatus == 'ALL' ||
              employee.registrationStatus ==
                  _selectedStatus;

      final matchesSearch =
          keyword.isEmpty ||
              employee.fullName
                  .toLowerCase()
                  .contains(keyword) ||
              employee.employeeCode
                  .toLowerCase()
                  .contains(keyword) ||
              (employee.companyName ?? '')
                  .toLowerCase()
                  .contains(keyword) ||
              (employee.departmentName ?? '')
                  .toLowerCase()
                  .contains(keyword) ||
              (employee.designation ?? '')
                  .toLowerCase()
                  .contains(keyword);

      return matchesStatus && matchesSearch;

    }).toList();

    result.sort(
          (first, second) =>
          first.fullName.toLowerCase().compareTo(
            second.fullName.toLowerCase(),
          ),
    );

    return result;
  }

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    _loadEmployees();
  }

  // ==========================================
  // LOAD CENTRAL EMPLOYEES
  // ==========================================

  Future<void> _loadEmployees() async {
    if (!mounted) return;

    if (!_canViewEmployees) {
      setState(() {
        _isLoading = false;
        _errorMessage =
        'You do not have permission to view employees';
      });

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
        _employees = employees;
      });

    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = error.toString();
      });

    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ==========================================
  // SEARCH EMPLOYEES
  // ==========================================

  void _searchEmployees(String keyword) {
    setState(() {
      _searchKeyword = keyword;
    });
  }

  void _clearSearch() {
    _searchController.clear();

    setState(() {
      _searchKeyword = '';
    });
  }

  // ==========================================
  // FILTER EMPLOYEES
  // ==========================================

  void _filterEmployees(String status) {
    setState(() {
      _selectedStatus = status;
    });
  }

  // ==========================================
  // STATUS COLOR
  // ==========================================

  Color _getStatusColor(String status) {
    switch (status) {
      case 'APPROVED':
        return Colors.green;

      case 'PENDING_APPROVAL':
        return Colors.orange;

      case 'REJECTED':
        return Colors.red;

      case 'INACTIVE':
        return Colors.grey;

      default:
        return Colors.blueGrey;
    }
  }

  // ==========================================
  // STATUS LABEL
  // ==========================================

  String _getStatusLabel(String status) {
    switch (status) {
      case 'APPROVED':
        return 'Approved';

      case 'PENDING_APPROVAL':
        return 'Pending Approval';

      case 'REJECTED':
        return 'Rejected';

      case 'INACTIVE':
        return 'Inactive';

      default:
        return status;
    }
  }

  // ==========================================
  // FORMAT DATE
  // ==========================================

  String _formatDate(dynamic value) {
    if (value == null) {
      return '-';
    }

    final date = value is DateTime
        ? value
        : DateTime.tryParse(value.toString());

    if (date == null) {
      return '-';
    }

    final localDate = date.toLocal();

    final day =
    localDate.day.toString().padLeft(2, '0');

    final month =
    localDate.month.toString().padLeft(2, '0');

    final year = localDate.year;

    final hour =
    localDate.hour.toString().padLeft(2, '0');

    final minute =
    localDate.minute.toString().padLeft(2, '0');

    return '$day/$month/$year $hour:$minute';
  }

  // ==========================================
  // DISPLAY OPTIONAL VALUE
  // ==========================================

  String _displayValue(dynamic value) {
    if (value == null ||
        value.toString().trim().isEmpty) {
      return 'Not assigned';
    }

    return value.toString();
  }

  // ==========================================
  // EMPLOYEE INITIALS
  // ==========================================

  String _getInitials(String fullName) {
    final names = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((name) => name.isNotEmpty)
        .toList();

    if (names.isEmpty) {
      return '?';
    }

    if (names.length == 1) {
      return names.first.characters.first
          .toUpperCase();
    }

    return (
        names.first.characters.first +
            names.last.characters.first
    ).toUpperCase();
  }

  // ==========================================
  // OPEN BIOMETRIC MANAGEMENT - HR ONLY
  // ==========================================

  Future<void> _openBiometricManagement(
      CentralEmployee employee,
      ) async {
    if (!_canManageBiometrics ||
        _isNavigating ||
        !mounted) {
      return;
    }

    setState(() {
      _isNavigating = true;
    });

    try {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              BiometricReenrollmentScreen(
                employeeId: employee.id,
              ),
        ),
      );

      if (!mounted) return;

      // Refresh employee status after reset
      // or biometric re-enrollment.

      await _loadEmployees();

    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          backgroundColor: Colors.red,
        ),
      );

    } finally {
      if (mounted) {
        setState(() {
          _isNavigating = false;
        });
      }
    }
  }

  // ==========================================
  // EMPLOYEE DETAILS BOTTOM SHEET
  // ==========================================

  Future<void> _showEmployeeDetails(
      CentralEmployee employee,
      ) async {
    if (_isNavigating || _isLoading) return;

    final statusColor = _getStatusColor(
      employee.registrationStatus,
    );

    final openBiometrics =
    await showModalBottomSheet<bool>(
      context: context,

      isScrollControlled: true,

      showDragHandle: true,

      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),

      builder: (sheetContext) {
        return SafeArea(
          child: SizedBox(
            height:
            MediaQuery.of(sheetContext)
                .size.height * 0.80,

            child: Column(
              children: [

                // EMPLOYEE INFORMATION

                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(20),

                    children: [

                      Center(
                        child: CircleAvatar(
                          radius: 40,

                          backgroundColor:
                          statusColor.withValues(
                            alpha: 0.12,
                          ),

                          child: Text(
                            _getInitials(
                              employee.fullName,
                            ),

                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      Text(
                        employee.fullName,

                        textAlign: TextAlign.center,

                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 6),

                      Text(
                        employee.employeeCode,

                        textAlign: TextAlign.center,

                        style: const TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                        ),
                      ),

                      const SizedBox(height: 12),

                      Center(
                        child: _buildStatusBadge(
                          employee.registrationStatus,
                        ),
                      ),

                      const Divider(height: 36),

                      const Text(
                        'Employee Information',

                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 12),

                      _buildDetailRow(
                        icon: Icons.badge_outlined,
                        label: 'Employee ID',
                        value: employee.id.toString(),
                      ),

                      _buildDetailRow(
                        icon: Icons.numbers,
                        label: 'Employee Code',
                        value: employee.employeeCode,
                      ),

                      _buildDetailRow(
                        icon: Icons.business,
                        label: 'Company',
                        value: _displayValue(
                          employee.companyName,
                        ),
                      ),

                      _buildDetailRow(
                        icon: Icons.account_tree,
                        label: 'Department',
                        value: _displayValue(
                          employee.departmentName,
                        ),
                      ),

                      _buildDetailRow(
                        icon: Icons.work_outline,
                        label: 'Designation',
                        value: _displayValue(
                          employee.designation,
                        ),
                      ),

                      _buildDetailRow(
                        icon: Icons.verified_user,
                        label: 'Registration Status',
                        value: _getStatusLabel(
                          employee.registrationStatus,
                        ),
                      ),

                      _buildDetailRow(
                        icon: Icons.calendar_today,
                        label: 'Registered At',
                        value: _formatDate(
                          employee.registeredAt,
                        ),
                      ),

                      _buildDetailRow(
                        icon: Icons.event_available,
                        label: 'Approved At',
                        value: _formatDate(
                          employee.approvedAt,
                        ),
                      ),

                      _buildDetailRow(
                        icon: Icons.update,
                        label: 'Last Updated',
                        value: _formatDate(
                          employee.updatedAt,
                        ),
                      ),

                      _buildDetailRow(
                        icon: Icons.access_time,
                        label: 'Attendance',
                        value: employee.attendanceEnabled
                            ? 'Enabled'
                            : 'Disabled',
                      ),

                      if (employee.isRejected)
                        _buildDetailRow(
                          icon: Icons.error_outline,
                          label: 'Rejection Reason',
                          value: _displayValue(
                            employee.rejectionReason,
                          ),
                        ),
                    ],
                  ),
                ),

                // HR BIOMETRIC MANAGEMENT BUTTON

                Padding(
                  padding: const EdgeInsets.all(20),

                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.stretch,

                    children: [

                      if (_canManageBiometrics)
                        FilledButton.icon(
                          onPressed: () {
                            Navigator.pop(
                              sheetContext,
                              true,
                            );
                          },

                          icon: const Icon(
                            Icons.fingerprint,
                          ),

                          label: const Text(
                            'MANAGE BIOMETRICS',
                          ),

                          style: FilledButton.styleFrom(
                            backgroundColor:
                            const Color(0xFF2563EB),

                            foregroundColor: Colors.white,

                            padding:
                            const EdgeInsets.all(16),
                          ),
                        ),

                      if (_canManageBiometrics)
                        const SizedBox(height: 12),

                      OutlinedButton(
                        onPressed: () {
                          Navigator.pop(
                            sheetContext,
                            false,
                          );
                        },

                        child: const Text('CLOSE'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    // Close employee details before navigating
    // to biometric management.

    if (!mounted) return;

    if (openBiometrics == true) {
      await _openBiometricManagement(employee);
    }
  }

  // ==========================================
  // EMPLOYEE DETAIL ROW
  // ==========================================

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 12,
      ),

      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [

          Icon(
            icon,
            size: 20,
            color: Colors.blueGrey,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Text(
              label,

              style: const TextStyle(
                color: Colors.grey,
              ),
            ),
          ),

          Expanded(
            child: Text(
              value,

              textAlign: TextAlign.end,

              style: const TextStyle(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // STATUS BADGE
  // ==========================================

  Widget _buildStatusBadge(String status) {
    final color = _getStatusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 6,
      ),

      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),

        borderRadius:
        BorderRadius.circular(20),
      ),

      child: Text(
        _getStatusLabel(status),

        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ==========================================
  // STATISTICS CARD
  // ==========================================

  Widget _buildStatisticCard({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
    required String status,
  }) {
    final selected =
        _selectedStatus == status;

    return SizedBox(
      width: 125,

      child: Card(
        elevation: 0,

        color: color.withValues(alpha: 0.08),

        shape: RoundedRectangleBorder(
          borderRadius:
          BorderRadius.circular(14),

          side: BorderSide(
            color: selected
                ? color
                : color.withValues(alpha: 0.15),

            width: selected ? 2 : 1,
          ),
        ),

        child: InkWell(
          borderRadius:
          BorderRadius.circular(14),

          onTap: () {
            _filterEmployees(status);
          },

          child: Padding(
            padding: const EdgeInsets.all(14),

            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,

              children: [

                Icon(
                  icon,
                  color: color,
                  size: 24,
                ),

                const SizedBox(height: 10),

                Text(
                  count.toString(),

                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  title,

                  style: TextStyle(
                    fontSize: 12,
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // STATISTICS SECTION
  // ==========================================

  Widget _buildStatistics() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,

      child: Row(
        children: [

          _buildStatisticCard(
            title: 'Total Employees',
            count: _totalEmployees,
            icon: Icons.people,
            color: Colors.blue,
            status: 'ALL',
          ),

          _buildStatisticCard(
            title: 'Approved',
            count: _approvedEmployees,
            icon: Icons.check_circle,
            color: Colors.green,
            status: 'APPROVED',
          ),

          _buildStatisticCard(
            title: 'Pending',
            count: _pendingEmployees,
            icon: Icons.pending_actions,
            color: Colors.orange,
            status: 'PENDING_APPROVAL',
          ),

          _buildStatisticCard(
            title: 'Rejected',
            count: _rejectedEmployees,
            icon: Icons.cancel,
            color: Colors.red,
            status: 'REJECTED',
          ),

          _buildStatisticCard(
            title: 'Inactive',
            count: _inactiveEmployees,
            icon: Icons.person_off,
            color: Colors.grey,
            status: 'INACTIVE',
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SEARCH FIELD
  // ==========================================

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,

      onChanged: _searchEmployees,

      decoration: InputDecoration(
        hintText: 'Search name, code or company',

        prefixIcon: const Icon(
          Icons.search,
        ),

        suffixIcon: _searchKeyword.isNotEmpty
            ? IconButton(
          onPressed: _clearSearch,

          icon: const Icon(Icons.clear),
        )
            : null,

        filled: true,

        border: OutlineInputBorder(
          borderRadius:
          BorderRadius.circular(12),
        ),
      ),
    );
  }

  // ==========================================
  // STATUS FILTER
  // ==========================================

  Widget _buildStatusFilter() {
    const statuses = {
      'ALL': 'All',
      'APPROVED': 'Approved',
      'PENDING_APPROVAL': 'Pending',
      'REJECTED': 'Rejected',
      'INACTIVE': 'Inactive',
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,

      child: Row(
        children: statuses.entries.map((entry) {
          return Padding(
            padding: const EdgeInsets.only(
              right: 8,
            ),

            child: ChoiceChip(
              label: Text(entry.value),

              selected:
              _selectedStatus == entry.key,

              onSelected: (_) {
                _filterEmployees(entry.key);
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  // ==========================================
  // EMPLOYEE LIST CARD
  // ==========================================

  Widget _buildEmployeeCard(
      CentralEmployee employee,
      ) {
    final statusColor = _getStatusColor(
      employee.registrationStatus,
    );

    return Card(
      elevation: 0,

      margin: const EdgeInsets.only(
        bottom: 10,
      ),

      shape: RoundedRectangleBorder(
        borderRadius:
        BorderRadius.circular(14),

        side: BorderSide(
          color: Colors.grey.withValues(
            alpha: 0.20,
          ),
        ),
      ),

      child: InkWell(
        borderRadius:
        BorderRadius.circular(14),

        onTap: _isNavigating
            ? null
            : () => _showEmployeeDetails(employee),

        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            children: [

              Row(
                crossAxisAlignment:
                CrossAxisAlignment.start,

                children: [

                  CircleAvatar(
                    radius: 25,

                    backgroundColor:
                    statusColor.withValues(
                      alpha: 0.12,
                    ),

                    child: Text(
                      _getInitials(
                        employee.fullName,
                      ),

                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  const SizedBox(width: 14),

                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,

                      children: [

                        Text(
                          employee.fullName,

                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          employee.employeeCode,

                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 13,
                          ),
                        ),

                        const SizedBox(height: 8),

                        _buildStatusBadge(
                          employee.registrationStatus,
                        ),
                      ],
                    ),
                  ),

                  const Icon(
                    Icons.chevron_right,
                    color: Colors.grey,
                  ),
                ],
              ),

              const Divider(height: 24),

              Row(
                children: [

                  const Icon(
                    Icons.business,
                    size: 16,
                    color: Colors.grey,
                  ),

                  const SizedBox(width: 8),

                  Expanded(
                    child: Text(
                      _displayValue(
                        employee.companyName,
                      ),

                      style: const TextStyle(
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              Row(
                children: [

                  const Icon(
                    Icons.account_tree,
                    size: 16,
                    color: Colors.grey,
                  ),

                  const SizedBox(width: 8),

                  Expanded(
                    child: Text(
                      _displayValue(
                        employee.departmentName,
                      ),

                      style: const TextStyle(
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),

              // QUICK BIOMETRIC MANAGEMENT - HR ONLY

              if (_canManageBiometrics) ...[

                const SizedBox(height: 12),

                SizedBox(
                  width: double.infinity,

                  child: OutlinedButton.icon(
                    onPressed: _isNavigating
                        ? null
                        : () =>
                        _openBiometricManagement(
                          employee,
                        ),

                    icon: const Icon(
                      Icons.fingerprint,
                      size: 20,
                    ),

                    label: const Text(
                      'Manage Biometrics',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // EMPTY STATE
  // ==========================================

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [

            const Icon(
              Icons.people_outline,
              size: 70,
              color: Colors.grey,
            ),

            const SizedBox(height: 16),

            const Text(
              'No employees found',

              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            const Text(
              'Try changing the search or filter.',

              textAlign: TextAlign.center,

              style: TextStyle(
                color: Colors.grey,
              ),
            ),

            const SizedBox(height: 16),

            OutlinedButton(
              onPressed: () {
                _searchController.clear();

                setState(() {
                  _searchKeyword = '';
                  _selectedStatus = 'ALL';
                });
              },

              child: const Text(
                'CLEAR FILTERS',
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // ERROR STATE
  // ==========================================

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [

            const Icon(
              Icons.error_outline,
              size: 60,
              color: Colors.red,
            ),

            const SizedBox(height: 16),

            const Text(
              'Unable to load employees',

              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            Text(
              _errorMessage ?? 'Unknown error',

              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 20),

            FilledButton.icon(
              onPressed: _loadEmployees,

              icon: const Icon(Icons.refresh),

              label: const Text('RETRY'),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // MAIN BODY
  // ==========================================

  Widget _buildBody() {
    if (!_canViewEmployees) {
      return const Center(
        child: Text('Access denied'),
      );
    }

    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_errorMessage != null) {
      return _buildErrorState();
    }

    final filteredEmployees =
        _filteredEmployees;

    return Column(
      children: [

        Padding(
          padding: const EdgeInsets.fromLTRB(
            16, 16, 16, 8,
          ),

          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,

            children: [

              _buildStatistics(),

              const SizedBox(height: 16),

              _buildSearchField(),

              const SizedBox(height: 12),

              _buildStatusFilter(),

              const SizedBox(height: 12),

              Row(
                children: [

                  Text(
                    '${filteredEmployees.length} employees',

                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const Spacer(),

                  Text(
                    widget.currentUser.role,

                    style: const TextStyle(
                      color: Colors.blueGrey,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        if (_isNavigating)
          const LinearProgressIndicator(),

        Expanded(
          child: filteredEmployees.isEmpty
              ? _buildEmptyState()

              : RefreshIndicator(
            onRefresh: _loadEmployees,

            child: ListView.builder(
              physics:
              const AlwaysScrollableScrollPhysics(),

              padding:
              const EdgeInsets.all(16),

              itemCount:
              filteredEmployees.length,

              itemBuilder: (context, index) {
                return _buildEmployeeCard(
                  filteredEmployees[index],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
      Theme.of(context).scaffoldBackgroundColor,

      appBar: AppBar(
        title: const Text(
          'Employee Management',
        ),

        actions: [

          if (_canViewEmployees)
            IconButton(
              tooltip: 'Refresh Employees',

              onPressed:
              _isLoading || _isNavigating
                  ? null
                  : _loadEmployees,

              icon: const Icon(Icons.refresh),
            ),
        ],
      ),

      body: SafeArea(
        child: _buildBody(),
      ),
    );
  }

  // ==========================================
  // DISPOSE
  // ==========================================

  @override
  void dispose() {
    _searchController.dispose();

    super.dispose();
  }
}