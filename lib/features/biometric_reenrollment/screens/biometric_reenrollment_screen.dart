import 'package:falcon_biometrics/features/biometric_reenrollment/screens/reenrollment_capture_screen.dart';
import 'package:flutter/material.dart';
import 'package:falcon_biometrics/features/biometric_reenrollment/models/biometric_status.dart';

import 'package:falcon_biometrics/features/biometric_reenrollment/services/biometric_reenrollment_service.dart';
import '../models/biometric_status.dart';
import '../services/biometric_reenrollment_service.dart';
import 'package:flutter/material.dart';

import '../models/biometric_status.dart';
import '../services/biometric_reenrollment_service.dart';
class BiometricReenrollmentScreen extends StatefulWidget {
  final int employeeId;

  // final Future<void> Function(
  //     BuildContext context,
  //     BiometricStatus status,
  //     ) onReenroll;

  const BiometricReenrollmentScreen({
    super.key,
    required this.employeeId,
    // required this.onReenroll,
  });

  @override
  State<BiometricReenrollmentScreen> createState() =>
      _BiometricReenrollmentScreenState();
}

class _BiometricReenrollmentScreenState
    extends State<BiometricReenrollmentScreen> {
  final BiometricReenrollmentService _service =
  BiometricReenrollmentService();

  BiometricStatus? _status;

  bool _isLoading = true;
  bool _isProcessing = false;

  String? _errorMessage;

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    _loadStatus();
  }

  // ==========================================
  // LOAD EMPLOYEE BIOMETRIC STATUS
  // ==========================================

  Future<void> _loadStatus() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final status = await _service.getStatus(
        widget.employeeId,
      );

      if (!mounted) return;

      setState(() {
        _status = status;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _status = null;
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
  // SHOW MESSAGE
  // ==========================================

  void _showMessage(
      String message, {
        bool isError = false,
      }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
        isError ? Colors.red : Colors.green,
      ),
    );
  }

  // ==========================================
  // RESET CONFIRMATION DIALOG
  // ==========================================

  Future<void> _confirmReset() async {
    final status = _status;

    if (status == null ||
        !status.canReset ||
        _isProcessing ||
        _isLoading) {
      return;
    }

    final reason = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ResetConfirmationDialog(
        employeeCode: status.employeeCode,
        fullName: status.fullName,
      ),
    );

    if (!mounted || reason == null) return;

    await _resetBiometrics(reason);
  }

  // ==========================================
  // RESET EMPLOYEE BIOMETRICS
  // ==========================================

  Future<void> _resetBiometrics(
      String reason,
      ) async {
    if (_isProcessing) return;

    setState(() {
      _isProcessing = true;
    });

    try {
      final result = await _service.resetBiometrics(
        employeeId: widget.employeeId,
        reason: reason,
        confirmed: true,
      );

      if (!mounted) return;

      setState(() {
        _status = result;
      });

      if (result.canReenroll) {
        _showMessage(
          'Biometrics reset successfully. '
              'Employee is ready for re-enrollment.',
        );
      } else {
        _showMessage(
          'Employee status updated. '
              'Please review the current status.',
        );
      }
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Reset could not be confirmed. '
            'Refreshing employee status. $error',
        isError: true,
      );

      // The server may have committed the reset
      // even if the network request timed out.

      await _loadStatus();
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  // ==========================================
  // OPEN RE-ENROLLMENT CAMERA
  // ==========================================

  Future<void> _openReenrollment() async {
    final status = _status;

    if (status == null ||
        !status.canReenroll ||
        _isProcessing ||
        _isLoading) {
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    try {
      final latestStatus =
      await _service.getStatus(widget.employeeId);

      if (!mounted) return;

      if (!latestStatus.canReenroll) {
        setState(() {
          _status = latestStatus;
        });

        _showMessage(
          'Employee is no longer eligible '
              'for re-enrollment.',
          isError: true,
        );

        return;
      }

      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => ReenrollmentCaptureScreen(
            employee: latestStatus,
          ),
        ),
      );
    } catch (error) {
      _showMessage(
        error.toString(),
        isError: true,
      );
    } finally {
      if (mounted) {
        await _loadStatus();
      }

      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  // ==========================================
  // RESET HISTORY
  // ==========================================

  Future<void> _showResetHistory() async {
    if (_isProcessing || _isLoading) return;

    setState(() {
      _isProcessing = true;
    });

    try {
      final response =
      await _service.getResetHistory(
        employeeId: widget.employeeId,
        page: 0,
        size: 20,
      );

      final records =
          response['content'] as List? ?? [];

      if (!mounted) return;

      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (context) {
          return SafeArea(
            child: SizedBox(
              height:
              MediaQuery.of(context).size.height *
                  0.65,
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Recent Biometric Reset History',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  Expanded(
                    child: records.isEmpty
                        ? const Center(
                      child: Text(
                        'No reset history available',
                      ),
                    )
                        : ListView.separated(
                      padding:
                      const EdgeInsets.all(16),
                      itemCount: records.length,
                      separatorBuilder:
                          (_, _) => const Divider(),
                      itemBuilder: (context, index) {
                        final record =
                        Map<String, dynamic>.from(
                          records[index] as Map,
                        );

                        return ListTile(
                          leading: const Icon(
                            Icons.history,
                          ),
                          title: Text(
                            record['resetReason']
                                ?.toString() ??
                                'Biometric reset',
                          ),
                          subtitle: Text(
                            'Reset by: '
                                '${record['resetBy']}\n'
                                'Deleted templates: '
                                '${record['deletedTemplateCount']}\n'
                                'Previous status: '
                                '${record['previousRegistrationStatus']}\n'
                                'Date: '
                                '${_formatDate(record['resetAt'])}',
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } catch (error) {
      _showMessage(
        error.toString(),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  String _formatDate(dynamic value) {
    final date = DateTime.tryParse(
      value?.toString() ?? '',
    );

    if (date == null) return '-';

    return date.toLocal().toString().split('.')[0];
  }

  // ==========================================
  // STATUS COLOR
  // ==========================================

  Color _getStatusColor(
      BiometricStatus status,
      ) {
    if (status.isApproved) {
      return Colors.green;
    }

    if (status.isPending) {
      return Colors.orange;
    }

    if (status.isRejected) {
      return Colors.red;
    }

    return Colors.grey;
  }

  // ==========================================
  // EMPLOYEE INFORMATION CARD
  // ==========================================

  Widget _buildEmployeeCard(
      BiometricStatus status,
      ) {
    final statusColor = _getStatusColor(status);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  radius: 28,
                  child: Icon(
                    Icons.person,
                    size: 32,
                  ),
                ),

                const SizedBox(width: 16),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        status.fullName,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        status.employeeCode,
                        style: const TextStyle(
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const Divider(height: 32),

            const Text('Registration Status'),

            const SizedBox(height: 8),

            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: statusColor.withValues(
                  alpha: 0.12,
                ),
                borderRadius:
                BorderRadius.circular(8),
              ),
              child: Text(
                status.registrationStatus
                    .replaceAll('_', ' '),
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // BIOMETRIC INFORMATION CARD
  // ==========================================

  Widget _buildBiometricCard(
      BiometricStatus status,
      ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            const Text(
              'Biometric Information',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 20),

            Row(
              children: [
                Expanded(
                  child: _buildMetric(
                    'Face Templates',
                    '${status.totalTemplates} / 3',
                  ),
                ),

                Expanded(
                  child: _buildMetric(
                    'Embedding Size',
                    '${status.embeddingDimension}',
                  ),
                ),
              ],
            ),

            const Divider(height: 32),

            _buildInformationRow(
              'Model Version',
              status.modelVersion ?? 'Not enrolled',
            ),

            _buildInformationRow(
              'Biometric Status',
              status.biometricCompleted
                  ? 'Completed'
                  : 'Incomplete',
            ),

            _buildInformationRow(
              'Attendance',
              status.attendanceEnabled
                  ? 'Enabled'
                  : 'Disabled',
            ),

            const Divider(height: 32),

            _buildPose(
              'Front Face',
              status.registeredPoses.contains('FRONT'),
            ),

            _buildPose(
              'Right Face',
              status.registeredPoses.contains('RIGHT'),
            ),

            _buildPose(
              'Left Face',
              status.registeredPoses.contains('LEFT'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetric(
      String label,
      String value,
      ) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.grey,
          ),
        ),

        const SizedBox(height: 8),

        Text(
          value,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildInformationRow(
      String label,
      String value,
      ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 8,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(label),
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

  Widget _buildPose(
      String label,
      bool registered,
      ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 10,
      ),
      child: Row(
        children: [
          Icon(
            registered
                ? Icons.check_circle
                : Icons.radio_button_unchecked,
            color: registered
                ? Colors.green
                : Colors.grey,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Text(label),
          ),

          Text(
            registered ? 'Registered' : 'Pending',
            style: TextStyle(
              color: registered
                  ? Colors.green
                  : Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ACTION BUTTONS
  // ==========================================

  Widget _buildActions(
      BiometricStatus status,
      ) {
    final disabled =
        _isProcessing || _isLoading;

    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.stretch,
      children: [
        if (status.canReset)
          OutlinedButton.icon(
            onPressed:
            disabled ? null : _confirmReset,

            icon: const Icon(Icons.refresh),

            label: const Text(
              'RESET BIOMETRICS',
            ),

            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red,
              padding: const EdgeInsets.all(16),
            ),
          ),

        if (status.canReenroll)
          FilledButton.icon(
            onPressed:
            disabled ? null : _openReenrollment,

            icon: const Icon(Icons.face),

            label: const Text(
              'CAPTURE NEW BIOMETRICS',
            ),

            style: FilledButton.styleFrom(
              padding: const EdgeInsets.all(16),
            ),
          ),

        if (status.requiresApproval)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    Icons.pending_actions,
                    color: Colors.orange,
                  ),

                  SizedBox(width: 12),

                  Expanded(
                    child: Text(
                      'Biometric enrollment completed. '
                          'HR identity verification and '
                          'employee approval are required.',
                    ),
                  ),
                ],
              ),
            ),
          ),

        if (status.isRejected || status.isInactive)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Biometric operations are unavailable '
                  'for this employee status.',
              textAlign: TextAlign.center,
            ),
          ),

        const SizedBox(height: 12),

        OutlinedButton.icon(
          onPressed:
          disabled ? null : _showResetHistory,

          icon: const Icon(Icons.history),

          label: const Text(
            'VIEW RESET HISTORY',
          ),

          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.all(16),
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
    return PopScope(
      canPop: !_isProcessing,

      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Employee Biometrics',
          ),

          actions: [
            IconButton(
              onPressed:
              _isProcessing || _isLoading
                  ? null
                  : _loadStatus,

              icon: const Icon(Icons.refresh),
            ),
          ],
        ),

        body: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_errorMessage != null || _status == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 48,
                color: Colors.red,
              ),

              const SizedBox(height: 16),

              Text(
                _errorMessage ??
                    'Employee status unavailable',
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 16),

              FilledButton(
                onPressed: _loadStatus,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final status = _status!;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_isProcessing)
          const LinearProgressIndicator(),

        _buildEmployeeCard(status),

        const SizedBox(height: 12),

        _buildBiometricCard(status),

        const SizedBox(height: 20),

        _buildActions(status),
      ],
    );
  }
}

// ==============================================
// RESET CONFIRMATION DIALOG
// ==============================================

class _ResetConfirmationDialog
    extends StatefulWidget {
  final String employeeCode;
  final String fullName;

  const _ResetConfirmationDialog({
    required this.employeeCode,
    required this.fullName,
  });

  @override
  State<_ResetConfirmationDialog> createState() =>
      _ResetConfirmationDialogState();
}

class _ResetConfirmationDialogState
    extends State<_ResetConfirmationDialog> {
  final TextEditingController _reasonController =
  TextEditingController();

  final GlobalKey<FormState> _formKey =
  GlobalKey<FormState>();

  bool _confirmed = false;

  @override
  void dispose() {
    _reasonController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reset Biometrics'),

      content: SingleChildScrollView(
        child: Form(
          key: _formKey,

          child: Column(
            mainAxisSize: MainAxisSize.min,

            crossAxisAlignment:
            CrossAxisAlignment.start,

            children: [
              Text(
                '${widget.fullName}\n'
                    '${widget.employeeCode}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 16),

              const Text(
                'This operation permanently removes '
                    'the current active face templates. '
                    'The employee must complete biometric '
                    're-enrollment and HR approval again.',
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: _reasonController,

                maxLines: 3,
                maxLength: 500,

                decoration: const InputDecoration(
                  labelText: 'Reset Reason',
                  border: OutlineInputBorder(),
                ),

                validator: (value) {
                  final reason =
                      value?.trim() ?? '';

                  if (reason.length < 5) {
                    return 'Enter at least 5 characters';
                  }

                  if (reason.length > 500) {
                    return 'Maximum 500 characters';
                  }

                  return null;
                },
              ),

              CheckboxListTile(
                contentPadding: EdgeInsets.zero,

                value: _confirmed,

                title: const Text(
                  'I confirm biometric reset',
                ),

                onChanged: (value) {
                  setState(() {
                    _confirmed = value ?? false;
                  });
                },
              ),
            ],
          ),
        ),
      ),

      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
          },

          child: const Text('CANCEL'),
        ),

        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Colors.red,
          ),

          onPressed: !_confirmed
              ? null
              : () {
            if (_formKey.currentState!
                .validate()) {
              Navigator.pop(
                context,
                _reasonController.text.trim(),
              );
            }
          },

          child: const Text('CONFIRM RESET'),
        ),
      ],
    );
  }
}