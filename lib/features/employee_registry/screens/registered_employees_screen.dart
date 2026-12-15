
import 'package:flutter/material.dart';

import '../models/registered_employee.dart';
import '../services/employee_registry_service.dart';

class RegisteredEmployeesScreen
    extends StatefulWidget {

  const RegisteredEmployeesScreen({
    super.key,
  });

  @override
  State<RegisteredEmployeesScreen> createState() =>
      _RegisteredEmployeesScreenState();
}

class _RegisteredEmployeesScreenState
    extends State<RegisteredEmployeesScreen> {

  final EmployeeRegistryService _registryService =
  EmployeeRegistryService();

  final TextEditingController _searchController =
  TextEditingController();

  List<RegisteredEmployee> _employees = [];

  bool _isLoading = true;

  bool _isDeleting = false;

  String? _errorMessage;

  String _searchQuery = '';

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    _loadEmployees();
  }

  // ==========================================
  // LOAD EMPLOYEES
  // ==========================================

  Future<void> _loadEmployees() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;

      _errorMessage = null;
    });

    try {
      final employees =
      await _registryService
          .getRegisteredEmployees();

      if (!mounted) return;

      setState(() {
        _employees = employees;

        _isLoading = false;
      });

    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;

        _errorMessage =
        'Unable to load registered employees';
      });

      debugPrint('Registry error: $error');
    }
  }

  // ==========================================
  // SEARCH EMPLOYEES
  // ==========================================

  List<RegisteredEmployee> get _filteredEmployees {
    final query =
    _searchQuery.trim().toUpperCase();

    if (query.isEmpty) {
      return _employees;
    }

    return _employees.where(
          (employee) => employee.employeeCode
          .toUpperCase()
          .contains(query),
    ).toList();
  }

  int get _totalTemplates {
    return _employees.fold<int>(
      0,
          (total, employee) =>
      total + employee.templateCount,
    );
  }

  int get _completedEmployees {
    return _employees.where(
          (employee) => employee.isComplete,
    ).length;
  }

  // ==========================================
  // DELETE EMPLOYEE
  // ==========================================

  Future<void> _deleteEmployee(
      RegisteredEmployee employee,
      ) async {

    if (_isDeleting || _isLoading) return;

    setState(() {
      _isDeleting = true;
    });

    try {
      final confirmed = await showDialog<bool>(
        context: context,

        builder: (dialogContext) {
          return AlertDialog(
            title: const Text(
              'Delete biometric registration?',
            ),

            content: Text(
              'Employee: ${employee.employeeCode}\n\n'
                  'All ${employee.templateCount} local '
                  'biometric templates will be deleted.\n\n'
                  'This action cannot be undone.',
            ),

            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(
                    dialogContext,
                    false,
                  );
                },

                child: const Text('CANCEL'),
              ),

              ElevatedButton(
                onPressed: () {
                  Navigator.pop(
                    dialogContext,
                    true,
                  );
                },

                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),

                child: const Text('DELETE'),
              ),
            ],
          );
        },
      );

      if (confirmed != true || !mounted) {
        return;
      }

      await _registryService.deleteEmployee(
        employee.employeeCode,
      );

      if (!mounted) return;

      await _loadEmployees();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${employee.employeeCode} '
                'local templates deleted',
          ),
        ),
      );

    } catch (error) {

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,

          content: Text(
            'Unable to delete biometric registration',
          ),
        ),
      );

    } finally {

      if (mounted) {
        setState(() {
          _isDeleting = false;
        });
      }
    }
  }

  // ==========================================
  // EMPLOYEE DETAILS
  // ==========================================

  Future<void> _viewEmployeeDetails(
      RegisteredEmployee employee,
      ) async {

    await showModalBottomSheet<void>(
      context: context,

      isScrollControlled: true,

      showDragHandle: true,

      builder: (context) {
        return SafeArea(
          child: FractionallySizedBox(
            heightFactor: 0.85,

            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),

              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.stretch,

                children: [

                  const Icon(
                    Icons.account_circle,

                    size: 80,

                    color: Color(0xFF2563EB),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    employee.employeeCode,

                    textAlign: TextAlign.center,

                    style: const TextStyle(
                      fontSize: 26,

                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    employee.isComplete
                        ? 'Three-pose templates available'
                        : 'Incomplete biometric registration',

                    textAlign: TextAlign.center,

                    style: TextStyle(
                      color: employee.isComplete
                          ? Colors.green
                          : Colors.orange,
                    ),
                  ),

                  const SizedBox(height: 20),

                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),

                      child: Column(
                        children: [

                          _detail(
                            'Employee Code',
                            employee.employeeCode,
                          ),

                          _detail(
                            'Total Templates',
                            '${employee.templateCount}',
                          ),

                          _detail(
                            'Total Feature Values',
                            '${employee.totalFeatures}',
                          ),

                          _detail(
                            'Registered Poses',
                            employee.registeredPoses
                                .join(', '),
                          ),

                          _detail(
                            'Model Version',
                            employee.modelVersions
                                .join(', '),
                          ),

                          _detail(
                            'First Capture',
                            _formatDate(
                              employee.registeredAt,
                            ),
                          ),

                          _detail(
                            'Last Capture',
                            _formatDate(
                              employee.lastCapturedAt,
                            ),
                          ),

                          _detail(
                            'Storage',
                            'Encrypted local storage',
                          ),

                          _detail(
                            'Central Registration',
                            'Not synchronized',
                          ),

                          _detail(
                            'Identity Verification',
                            'Not verified',
                          ),

                          _detail(
                            'Liveness',
                            'Not verified',
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  const Text(
                    'Registered Face Templates',

                    style: TextStyle(
                      fontSize: 18,

                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 12),

                  ...employee.templates.map(
                        (template) => Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),

                        child: Column(
                          children: [

                            ListTile(
                              contentPadding:
                              EdgeInsets.zero,

                              leading: const CircleAvatar(
                                child: Icon(Icons.face),
                              ),

                              title: Text(
                                '${template.pose.toUpperCase()} FACE',
                              ),

                              subtitle: const Text(
                                'Stored biometric template',
                              ),
                            ),

                            const Divider(),

                            _detail(
                              'Embedding Dimensions',
                              '${template.embedding.length}',
                            ),

                            _detail(
                              'Model',
                              template.modelVersion,
                            ),

                            _detail(
                              'Captured At',
                              _formatDate(
                                template.createdAt,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  OutlinedButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },

                    child: const Text('CLOSE'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ==========================================
  // DATE FORMAT
  // ==========================================

  String _formatDate(DateTime? date) {
    if (date == null) {
      return 'Not available';
    }

    return date
        .toLocal()
        .toString()
        .split('.')
        .first;
  }

  // ==========================================
  // DISPOSE
  // ==========================================

  @override
  void dispose() {
    _searchController.dispose();

    super.dispose();
  }

  // ==========================================
  // MAIN UI
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Registered Employees',
        ),

        actions: [
          IconButton(
            onPressed: _isLoading || _isDeleting
                ? null
                : _loadEmployees,

            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            children: [

              _buildStatistics(),

              const SizedBox(height: 16),

              TextField(
                controller: _searchController,

                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },

                decoration: InputDecoration(
                  labelText: 'Search Employee Code',

                  prefixIcon: const Icon(
                    Icons.search,
                  ),

                  suffixIcon: IconButton(
                    onPressed: () {
                      _searchController.clear();

                      setState(() {
                        _searchQuery = '';
                      });
                    },

                    icon: const Icon(Icons.clear),
                  ),

                  border: OutlineInputBorder(
                    borderRadius:
                    BorderRadius.circular(12),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              Expanded(
                child: _buildEmployeeList(),
              ),

              const SizedBox(height: 10),

              const Text(
                'Local biometric registry — '
                    'development testing only',

                textAlign: TextAlign.center,

                style: TextStyle(
                  fontSize: 12,

                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // STATISTICS
  // ==========================================

  Widget _buildStatistics() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Row(
          children: [

            Expanded(
              child: _statistic(
                'Employees',
                '${_employees.length}',
                Icons.groups,
                Colors.blue,
              ),
            ),

            Expanded(
              child: _statistic(
                'Templates',
                '$_totalTemplates',
                Icons.fingerprint,
                Colors.green,
              ),
            ),

            Expanded(
              child: _statistic(
                'Complete',
                '$_completedEmployees',
                Icons.check_circle,
                Colors.teal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statistic(
      String label,
      String value,
      IconData icon,
      Color color,
      ) {
    return Column(
      children: [

        Icon(
          icon,

          color: color,

          size: 30,
        ),

        const SizedBox(height: 8),

        Text(
          value,

          style: TextStyle(
            fontSize: 25,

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
    );
  }

  // ==========================================
  // EMPLOYEE LIST
  // ==========================================

  Widget _buildEmployeeList() {

    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment:
          MainAxisAlignment.center,

          children: [

            const Icon(
              Icons.error_outline,

              size: 50,

              color: Colors.red,
            ),

            const SizedBox(height: 12),

            Text(_errorMessage!),

            TextButton(
              onPressed: _loadEmployees,

              child: const Text('RETRY'),
            ),
          ],
        ),
      );
    }

    final employees = _filteredEmployees;

    if (employees.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment:
          MainAxisAlignment.center,

          children: [

            const Icon(
              Icons.people_outline,

              size: 70,

              color: Colors.grey,
            ),

            const SizedBox(height: 12),

            Text(
              _searchQuery.trim().isEmpty
                  ? 'No registered employees'
                  : 'No matching employees',

              style: const TextStyle(
                fontSize: 17,

                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadEmployees,

      child: ListView.builder(
        physics:
        const AlwaysScrollableScrollPhysics(),

        itemCount: employees.length,

        itemBuilder: (context, index) {
          return _buildEmployeeCard(
            employees[index],
          );
        },
      ),
    );
  }

  // ==========================================
  // EMPLOYEE CARD
  // ==========================================

  Widget _buildEmployeeCard(
      RegisteredEmployee employee,
      ) {

    final color = employee.isComplete
        ? Colors.green
        : Colors.orange;

    return Card(
      margin: const EdgeInsets.only(
        bottom: 12,
      ),

      child: Padding(
        padding: const EdgeInsets.all(12),

        child: Column(
          children: [

            Row(
              children: [

                CircleAvatar(
                  radius: 25,

                  backgroundColor:
                  color.withAlpha(30),

                  child: Icon(
                    Icons.person,

                    color: color,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,

                    children: [

                      Text(
                        employee.employeeCode,

                        style: const TextStyle(
                          fontSize: 17,

                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        '${employee.templateCount} '
                            'biometric templates',
                      ),

                      Text(
                        employee.isComplete
                            ? 'Complete templates'
                            : 'Incomplete templates',

                        style: TextStyle(
                          color: color,

                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                IconButton(
                  onPressed: _isDeleting
                      ? null
                      : () => _deleteEmployee(employee),

                  icon: const Icon(
                    Icons.delete_outline,

                    color: Colors.red,
                  ),

                  tooltip: 'Delete local templates',
                ),
              ],
            ),

            const Divider(),

            Wrap(
              spacing: 8,

              runSpacing: 6,

              children: [

                _poseChip(
                  'Front',
                  employee.registeredPoses
                      .contains('front'),
                ),

                _poseChip(
                  'Right',
                  employee.registeredPoses
                      .contains('right'),
                ),

                _poseChip(
                  'Left',
                  employee.registeredPoses
                      .contains('left'),
                ),
              ],
            ),

            const SizedBox(height: 10),

            SizedBox(
              width: double.infinity,

              child: OutlinedButton.icon(
                onPressed: _isDeleting
                    ? null
                    : () => _viewEmployeeDetails(
                  employee,
                ),

                icon: const Icon(
                  Icons.analytics_outlined,
                ),

                label: const Text(
                  'VIEW BIOMETRIC DETAILS',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // POSE CHIP
  // ==========================================

  Widget _poseChip(
      String label,
      bool available,
      ) {
    return Chip(
      avatar: Icon(
        available
            ? Icons.check_circle
            : Icons.cancel_outlined,

        color: available
            ? Colors.green
            : Colors.grey,

        size: 18,
      ),

      label: Text(label),
    );
  }

  // ==========================================
  // DETAIL ROW
  // ==========================================

  Widget _detail(
      String label,
      String value,
      ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 7,
      ),

      child: Row(
        children: [

          Expanded(
            child: Text(label),
          ),

          Expanded(
            child: Text(
              value,

              textAlign: TextAlign.right,

              style: const TextStyle(
                fontWeight: FontWeight.bold,

                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
