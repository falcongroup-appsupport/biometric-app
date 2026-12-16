import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import 'package:falcon_biometrics/core/theme/app_theme.dart';

import '../../camera/services/camera_service.dart';
import '../../camera/services/ios_frame_capture_service.dart';
import '../../camera/widgets/face_guide_painter.dart';

import '../../face_recognition/services/face_embedding_service.dart';

import '../models/face_pose.dart';
import '../models/face_capture_result.dart';
import '../models/face_enrollment_result.dart';

import '../services/face_enrollment_service.dart';

import 'enrollment_result_screen.dart';
import '../../employee_registration/models/central_registration_request.dart';

import '../../employee_registration/models/central_registration_response.dart';

import '../../employee_registration/services/central_registration_service.dart';

import '../../../core/network/api_exception.dart';
class FaceEnrollmentScreen extends StatefulWidget {
  const FaceEnrollmentScreen({super.key});

  @override
  State<FaceEnrollmentScreen> createState() =>
      _FaceEnrollmentScreenState();
}

class _FaceEnrollmentScreenState
    extends State<FaceEnrollmentScreen>
    with WidgetsBindingObserver {

  // ==================================================
  // SERVICES
  // ==================================================
  final CentralRegistrationService _centralRegistrationService =
  CentralRegistrationService();

  CentralRegistrationRequest? _pendingRegistrationRequest;

  CentralRegistrationResponse? _centralRegistrationResult;

  

  final CameraService _cameraService =
  CameraService();

  final _iosFrameCapture = IosFrameCaptureService();

  final FaceEnrollmentService _enrollmentService =
  FaceEnrollmentService();

  

  final TextEditingController _employeeController =
  TextEditingController();
  String? _enrollingEmployeeName;

  // ==================================================
  // CAMERA
  // ==================================================

  CameraController? _cameraController;

  Timer? _captureTimer;

  Future<void>? _captureTask;

  Future<void> _cameraOperation = Future.value();

  // ==================================================
  // ENROLLMENT DATA
  // ==================================================

  final List<FacePose> _poses = FacePose.values;

  final List<FaceCaptureResult> _captures = [];

  FaceEnrollmentResult? _enrollmentResult;

  String? _enrollingEmployeeCode;

  int _currentStep = 0;

  // ==================================================
  // DATABASE STATISTICS
  // ==================================================

  

  // ==================================================
  // STATE VARIABLES
  // ==================================================

  bool _isLoading = true;

  bool _isProcessing = false;

  bool _isEnrolling = false;

  bool _isCompleted = false;

  bool _isActive = true;

  bool _isDisposed = false;

  bool _isViewingReport = false;

  bool _isSaving = false;

  bool _isSaved = false;

  final bool _isCheckingEmployee = false;

  String _message = 'Enter employee full name';

  String? _errorMessage;

  bool get _canUpdate =>
      mounted && !_isDisposed;

  // ==================================================
  // INITIALIZATION
  // ==================================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _scheduleCameraUpdate();


  }

  // ==================================================
  // LOAD DATABASE STATISTICS
  // ==================================================

  

  // ==================================================
  // CAMERA OPERATION MANAGEMENT
  // ==================================================

  void _scheduleCameraUpdate() {
    _cameraOperation = _cameraOperation.then(
          (_) async {
        try {
          if (_isDisposed ||
              !_isActive ||
              _isViewingReport) {

            await _releaseCamera();

          } else if (_cameraController == null) {

            await _initializeCamera();
          }

        } catch (error) {

          debugPrint(
            'Camera operation error: $error',
          );
        }
      },
    );
  }

  // ==================================================
  // INITIALIZE CAMERA AND MODEL
  // ==================================================

  Future<void> _initializeCamera() async {
    if (!_canUpdate ||
        !_isActive ||
        _isViewingReport) {
      return;
    }

    setState(() {
      _isLoading = true;

      _errorMessage = null;
    });

    CameraController? controller;

    try {
      await _enrollmentService.initialize();

      if (!_canUpdate ||
          !_isActive ||
          _isViewingReport) {
        return;
      }

      controller =
      await _cameraService.initializeCamera();

      if (!_canUpdate ||
          !_isActive ||
          _isViewingReport) {

        await controller.dispose();

        return;
      }

      setState(() {
        _cameraController = controller;

        _isLoading = false;
      });

      debugPrint(
        'Camera and MobileFaceNet initialized',
      );

    } catch (error) {

      if (controller != null) {
        await controller.dispose();
      }

      if (!_canUpdate) return;

      setState(() {
        _cameraController = null;

        _isLoading = false;

        _errorMessage = error.toString();
      });
    }
  }

  // ==================================================
  // START ENROLLMENT
  // ==================================================
  Future<void> _startEnrollment() async {
    final name = _employeeController.text.trim();
    if (name.isEmpty || name.length > 150) {
      _showMessage('Enter a valid full name (maximum 150 characters)', isError: true);
      return;
    }
    if (!_canUpdate || !_isActive || _isProcessing || _isEnrolling ||
        _isCompleted || _isSaving || _isLoading || _isViewingReport ||
        _pendingRegistrationRequest != null ||
        _cameraController?.value.isInitialized != true) return;
    FocusScope.of(context).unfocus();
    _captureTimer?.cancel();
    setState(() {
      _captures.clear();
      _enrollmentResult = null;
      _centralRegistrationResult = null;
      _enrollingEmployeeName = name;
      _enrollingEmployeeCode = _centralRegistrationService.generateRegistrationId();
      _currentStep = 0;
      _isEnrolling = true;
      _isCompleted = false;
      _isSaved = false;
      _message = _poses.first.label;
    });
    _captureTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!_isProcessing && _isEnrolling && _isActive && !_isDisposed) {
        _captureTask = _captureFace();
      }
    });
  }

  // ==================================================
  // CAPTURE FACE AND GENERATE EMBEDDING
  // ==================================================

  Future<void> _captureFace() async {
    final controller = _cameraController;

    if (controller == null ||
        !controller.value.isInitialized ||
        controller.value.isTakingPicture ||
        _isProcessing ||
        !_isEnrolling ||
        !_isActive ||
        _isDisposed ||
        _currentStep >= _poses.length) {
      return;
    }

    _isProcessing = true;

    final requiredPose = _poses[_currentStep];

    XFile? image;

    if (_canUpdate) {
      setState(() {});
    }

    try {
      final FaceCaptureResult capture;
      if (Platform.isIOS) {
        final frame = await _iosFrameCapture.capture(controller);
        if (!_canUpdate || !_isActive || !_isEnrolling ||
            _cameraController != controller) return;
        capture = await _enrollmentService.captureTemplateFromFrame(
          frame,
          requiredPose,
        );
      } else {
        image = await controller.takePicture();
        capture = await _enrollmentService.captureTemplate(
          image.path,
          requiredPose,
        );
      }

      if (!_canUpdate ||
          !_isActive ||
          !_isEnrolling ||
          _cameraController != controller) {
        return;
      }

      if (capture.embeddingDimensions != 128) {
        throw StateError(
          'Invalid embedding dimensions',
        );
      }

      setState(() {
        _captures.add(capture);

        _currentStep++;

        if (_currentStep >= _poses.length) {

          _enrollmentResult = FaceEnrollmentResult(
            employeeCode: _enrollingEmployeeCode!,

            modelVersion:
            FaceEmbeddingService.modelVersion,

            captures: _captures,

            enrolledAt: DateTime.now(),
          );

          _isCompleted = true;

          _isEnrolling = false;

          _message =
          'Biometric templates generated successfully';

          _captureTimer?.cancel();

        } else {

          _message = _poses[_currentStep].label;
        }
      });

      // Diagnostic information.
      // Raw embeddings are not printed.

      debugPrint('-------------------------');

      debugPrint('Pose: ${capture.pose.name}');

      debugPrint('Yaw: ${capture.yawAngle}');

      debugPrint('Pitch: ${capture.pitchAngle}');

      debugPrint('Roll: ${capture.rollAngle}');

      debugPrint(
        'Face resolution: '
            '${capture.faceWidth} x ${capture.faceHeight}',
      );

      debugPrint(
        'Embedding dimensions: '
            '${capture.embeddingDimensions}',
      );

      debugPrint(
        'Processing: ${capture.processingTimeMs} ms',
      );

      debugPrint('-------------------------');

    } catch (error, stack) {
      if (Platform.isIOS) {
        debugPrint('[IOS ENROLLMENT] Capture failed: $error\n$stack');
      }

      if (!_canUpdate ||
          !_isActive ||
          !_isEnrolling) {
        return;
      }

      setState(() {
        _message = _formatError(error);
      });

    } finally {

      // Delete temporary face photograph.

      if (image != null) {
        try {
          await File(image.path).delete();

        } catch (error) {

          debugPrint(
            'Temporary image cleanup failed: $error',
          );
        }
      }

      _isProcessing = false;

      if (_canUpdate) {
        setState(() {});
      }
    }
  }

  // ==================================================
  // SAVE BIOMETRIC TEMPLATES
  // ==================================================

  Future<void> _saveEnrollment() async {
    final result = _enrollmentResult;
    if (result == null || !result.isCompleted || _isSaving || _isSaved ||
        _isProcessing || _isViewingReport || !_isActive) return;
    final request = _pendingRegistrationRequest ?? CentralRegistrationRequest(
      registrationId: _enrollingEmployeeCode!,
      fullName: _enrollingEmployeeName!,
      modelVersion: result.modelVersion,
      captures: result.captures,
    );
    if (!request.isValid) {
      _showMessage('Invalid registration data. Reset and capture again.', isError: true);
      return;
    }
    setState(() {
      _pendingRegistrationRequest = request;
      _isSaving = true;
      _message = 'Submitting central registration...';
    });
    try {
      final response = await _centralRegistrationService.registerEmployee(request);
      if (!_canUpdate) return;
      setState(() {
        _centralRegistrationResult = response;
        _pendingRegistrationRequest = null;
        _isSaved = true;
        _message = '${response.employeeCode}: ${response.registrationStatus}';
      });
      _showMessage('Registration saved: ${response.employeeCode}');
    } catch (error) {
      if (!_canUpdate) return;
      setState(() { _message = _formatError(error); });
      _showMessage(_formatError(error), isError: true);
    } finally {
      if (_canUpdate) setState(() { _isSaving = false; });
    }
  }

  // ==================================================
  // RESET ENROLLMENT
  // ==================================================

  void _resetEnrollment() {
    if (_pendingRegistrationRequest != null) {
      _showMessage('Retry the pending submission before resetting.', isError: true);
      return;
    }
    if (_isProcessing ||
        _isSaving ||
        _isCheckingEmployee ||
        _isViewingReport) {
      return;
    }

    _captureTimer?.cancel();

    setState(() {
      _captures.clear();

      _enrollmentResult = null;

      _enrollingEmployeeCode = null;

      _employeeController.clear();
      _enrollingEmployeeName = null;
      _centralRegistrationResult = null;

      _currentStep = 0;

      _isEnrolling = false;

      _isCompleted = false;

      _isSaved = false;

      _message = 'Enter employee full name';
    });
  }

  // ==================================================
  // VIEW BIOMETRIC REPORT
  // ==================================================

  Future<void> _viewBiometricReport() async {
    final result = _enrollmentResult;

    if (result == null ||
        _isProcessing ||
        _isSaving ||
        _isViewingReport) {
      return;
    }

    setState(() {
      _isViewingReport = true;
    });

    // Release camera before opening report.

    _scheduleCameraUpdate();

    await _cameraOperation;

    if (!_canUpdate) return;

    try {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              EnrollmentResultScreen(
                result: result,
                registration: _centralRegistrationResult,
                employeeName: _enrollingEmployeeName,
              ),
        ),
      );

    } finally {

      if (_canUpdate) {
        setState(() {
          _isViewingReport = false;
        });

        _scheduleCameraUpdate();
      }
    }
  }

  // ==================================================
  // RELEASE CAMERA
  // ==================================================

  Future<void> _releaseCamera() async {
    final controller = _cameraController;

    _cameraController = null;

    if (_canUpdate) {
      setState(() {});
    }

    try {
      await _captureTask;

    } finally {

      if (controller != null) {
        await controller.dispose();
      }
    }
  }

  // ==================================================
  // APPLICATION LIFECYCLE
  // ==================================================

  @override
  void didChangeAppLifecycleState(
      AppLifecycleState state,
      ) {
    if (state == AppLifecycleState.resumed) {

      _isActive = true;

      _scheduleCameraUpdate();

  

    } else if (
    state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {

      _isActive = false;

      _captureTimer?.cancel();

      if (_canUpdate && _isEnrolling) {
        setState(() {
          _isEnrolling = false;

          _isCompleted = false;

          _currentStep = 0;

          _captures.clear();

          _enrollmentResult = null;

          _enrollingEmployeeCode = null;

          _message = 'Restart enrollment';
        });
      }

      _scheduleCameraUpdate();
    }
  }

  // ==================================================
  // ERROR FORMATTING
  // ==================================================

  String _formatError(Object error) {
    if (error is ApiException) return error.message;
    if (error is StateError) {
      return error.message.toString();
    }

    return error.toString();
  }

  // ==================================================
  // SNACKBAR
  // ==================================================

  void _showMessage(
      String message, {
        bool isError = false,
      }) {
    if (!_canUpdate) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError
            ? Colors.red.shade700
            : Colors.green.shade700,

        content: Text(message),
      ),
    );
  }

  // ==================================================
  // DISPOSE
  // ==================================================

  @override
  void dispose() {
    _isDisposed = true;

    _isActive = false;

    _isEnrolling = false;

    _captureTimer?.cancel();

    WidgetsBinding.instance.removeObserver(this);

    _employeeController.dispose();

    _captures.clear();

    _enrollmentResult = null;

    _cameraOperation = _cameraOperation.then(
          (_) async {
        try {
          await _releaseCamera();

        } finally {

          await _enrollmentService.dispose();
        }
      },
    ).catchError((Object error) {
      debugPrint('Resource cleanup failed: $error');
    });

    super.dispose();
  }

  // ==================================================
  // MAIN USER INTERFACE
  // ==================================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSaving,
      child: Scaffold(
      appBar: AppBar(
        title: const Text('Face Enrollment'),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.stretch,

            children: [

              // Company header.

              const Text(
                'FALCON GROUP',

                textAlign: TextAlign.center,

                style: TextStyle(
                  fontSize: 26,

                  fontWeight: FontWeight.bold,

                  color: AppTheme.primaryColor,
                ),
              ),

              const SizedBox(height: 5),

              const Text(
                'Employee Biometric Registration',

                textAlign: TextAlign.center,

                style: TextStyle(
                  fontSize: 16,

                  color: Colors.grey,
                ),
              ),

              const SizedBox(height: 20),

              // Database statistics.

              

              const SizedBox(height: 16),

              // Employee code.

              TextField(
                controller: _employeeController,

                textCapitalization:
                TextCapitalization.words,

                enabled: !_isEnrolling &&
                    !_isCompleted &&
                    !_isProcessing &&
                    !_isSaving &&
                    !_isCheckingEmployee,

                decoration: const InputDecoration(
                  labelText: 'Employee Full Name',

                  hintText: 'Enter employee full name',

                  prefixIcon: Icon(
                    Icons.badge_outlined,
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Progress card.

              _buildProgressCard(),

              const SizedBox(height: 16),

              // Camera preview.

              SizedBox(
                height: 320,

                child: _buildCameraPreview(),
              ),

              const SizedBox(height: 16),

              // Status message.

              _buildStatusMessage(),

              const SizedBox(height: 16),

              // Individual pose results.

              ...List.generate(
                _poses.length,
                    (index) => _buildPoseCard(index),
              ),

              const SizedBox(height: 16),

              // Enrollment summary.

              if (_enrollmentResult != null)
                _buildEnrollmentSummary(),

              const SizedBox(height: 16),

              // Start enrollment button.

              _buildStartButton(),

              // Save biometric templates.

              if (_isCompleted &&
                  _enrollmentResult != null) ...[

                const SizedBox(height: 12),

                _buildSaveButton(),

                const SizedBox(height: 12),

                _buildReportButton(),
              ],

              const SizedBox(height: 12),

              // Reset enrollment.

              OutlinedButton.icon(
                onPressed: _isProcessing ||
                    _isSaving ||
                    _isCheckingEmployee ||
                    _isViewingReport
                    ? null
                    : _resetEnrollment,

                icon: const Icon(Icons.refresh),

                label: const Text('RESET'),

                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(
                    double.infinity,
                    50,
                  ),
                ),
              ),

              const SizedBox(height: 20),

              const Text(
                'MobileFaceNet Recognition Engine',

                textAlign: TextAlign.center,

                style: TextStyle(
                  fontWeight: FontWeight.bold,

                  color: Colors.grey,
                ),
              ),

              const SizedBox(height: 5),

              const Text(
                'Development testing only. '
                    'Registration is submitted to the central server. '
                    'Employee identity and liveness '
                    'are not yet verified.',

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
    ));
  }

  // ==================================================
  // DATABASE STATISTICS CARD
  // ==================================================

  

  // ==================================================
  // PROGRESS CARD
  // ==================================================

  Widget _buildProgressCard() {
    final progress =
        _currentStep / _poses.length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          children: [

            Row(
              mainAxisAlignment:
              MainAxisAlignment.spaceBetween,

              children: [
                const Text(
                  'Enrollment Progress',

                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),

                Text(
                  '${(progress * 100).round()}%',

                  style: const TextStyle(
                    fontWeight: FontWeight.bold,

                    fontSize: 18,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            LinearProgressIndicator(
              value: progress,

              minHeight: 10,

              borderRadius:
              BorderRadius.circular(10),

              color: Colors.green,

              backgroundColor:
              Colors.grey.shade200,
            ),

            const SizedBox(height: 10),

            Text(
              '$_currentStep of ${_poses.length} '
                  'biometric templates generated',
            ),
          ],
        ),
      ),
    );
  }

  // ==================================================
  // CAMERA PREVIEW
  // ==================================================

  Widget _buildCameraPreview() {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment:
          MainAxisAlignment.center,

          children: [
            CircularProgressIndicator(),

            SizedBox(height: 12),

            Text(
              'Initializing biometric engine...',
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment:
            MainAxisAlignment.center,

            children: [

              const Icon(
                Icons.error_outline,

                color: Colors.red,

                size: 45,
              ),

              const SizedBox(height: 10),

              Text(
                _errorMessage!,

                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 12),

              ElevatedButton(
                onPressed: _scheduleCameraUpdate,

                child: const Text('RETRY'),
              ),
            ],
          ),
        ),
      );
    }

    final controller = _cameraController;

    if (controller == null ||
        !controller.value.isInitialized) {

      return const Center(
        child: Text('Camera unavailable'),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),

      child: Container(
        color: Colors.black,

        child: Stack(
          fit: StackFit.expand,

          children: [

            Center(
              child: CameraPreview(controller),
            ),

            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: FaceGuidePainter(
                    isFaceDetected: _isCompleted,
                  ),
                ),
              ),
            ),

            Positioned(
              top: 12,
              left: 12,

              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,

                  vertical: 6,
                ),

                decoration: BoxDecoration(
                  color: Colors.black54,

                  borderRadius:
                  BorderRadius.circular(20),
                ),

                child: const Row(
                  children: [

                    Icon(
                      Icons.circle,

                      color: Colors.greenAccent,

                      size: 10,
                    ),

                    SizedBox(width: 6),

                    Text(
                      'LIVE',

                      style: TextStyle(
                        color: Colors.white,

                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (_isProcessing)
              const Positioned(
                bottom: 15,
                left: 0,
                right: 0,

                child: Center(
                  child: CircularProgressIndicator(
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ==================================================
  // STATUS MESSAGE
  // ==================================================

  Widget _buildStatusMessage() {
    final color = _isCompleted
        ? Colors.green
        : AppTheme.primaryColor;

    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: _isCompleted
            ? Colors.green.shade50
            : Colors.blueGrey.shade50,

        borderRadius: BorderRadius.circular(12),

        border: Border.all(
          color: color.withAlpha(60),
        ),
      ),

      child: Row(
        children: [

          Icon(
            _isCompleted
                ? Icons.check_circle
                : Icons.face,

            color: color,

            size: 32,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Text(
              _message,

              style: TextStyle(
                fontSize: 16,

                fontWeight: FontWeight.bold,

                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // INDIVIDUAL POSE CARD
  // ==================================================

  Widget _buildPoseCard(int index) {
    final pose = _poses[index];

    final isDone = index < _captures.length;

    final isCurrent =
        index == _currentStep && _isEnrolling;

    final FaceCaptureResult? capture =
    isDone ? _captures[index] : null;

    final Color statusColor = isDone
        ? Colors.green
        : isCurrent
        ? Colors.blue
        : Colors.grey;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),

        child: Column(
          children: [

            Row(
              children: [

                CircleAvatar(
                  backgroundColor:
                  statusColor.withAlpha(30),

                  child: Icon(
                    isDone
                        ? Icons.check_circle
                        : Icons.face,

                    color: statusColor,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,

                    children: [

                      Text(
                        '${pose.name.toUpperCase()} FACE',

                        style: const TextStyle(
                          fontWeight: FontWeight.bold,

                          fontSize: 15,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        isDone
                            ? 'Embedding generated'
                            : isCurrent
                            ? pose.label
                            : 'Waiting for capture',

                        style: TextStyle(
                          color: statusColor,

                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                Icon(
                  isDone
                      ? Icons.check_circle
                      : isCurrent
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,

                  color: statusColor,
                ),
              ],
            ),

            if (capture != null) ...[

              const Divider(),

              _buildDetailRow(
                'Embedding dimensions',

                '${capture.embeddingDimensions}',
              ),

              _buildDetailRow(
                'Yaw angle',

                '${capture.yawAngle.toStringAsFixed(2)}°',
              ),

              _buildDetailRow(
                'Pitch angle',

                '${capture.pitchAngle.toStringAsFixed(2)}°',
              ),

              _buildDetailRow(
                'Roll angle',

                '${capture.rollAngle.toStringAsFixed(2)}°',
              ),

              _buildDetailRow(
                'Face resolution',

                '${capture.faceWidth} × '
                    '${capture.faceHeight}',
              ),

              _buildDetailRow(
                'Processing time',

                '${capture.processingTimeMs} ms',
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==================================================
  // ENROLLMENT SUMMARY
  // ==================================================

  Widget _buildEnrollmentSummary() {
    final result = _enrollmentResult!;

    return Card(
      color: Colors.green.shade50,

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          children: [

            const Icon(
              Icons.check_circle,

              color: Colors.green,

              size: 55,
            ),

            const SizedBox(height: 10),

            Text(
              _isSaved
                  ? 'CENTRAL REGISTRATION SAVED'
                  : 'BIOMETRIC CAPTURE COMPLETED',

              textAlign: TextAlign.center,

              style: const TextStyle(
                fontWeight: FontWeight.bold,

                fontSize: 18,

                color: Colors.green,
              ),
            ),

            const Divider(),

            _buildDetailRow(
              'Employee code',

              _centralRegistrationResult?.employeeCode ?? 'Not assigned',
            ),
            _buildDetailRow(
              'Employee name',
              _enrollingEmployeeName ?? '',
            ),

            _buildDetailRow(
              'Recognition model',

              'MobileFaceNet',
            ),

            _buildDetailRow(
              'Model version',

              result.modelVersion,
            ),

            _buildDetailRow(
              'Templates generated',

              '${result.totalTemplates}',
            ),

            _buildDetailRow(
              'Total biometric values',

              '${result.totalFeatures}',
            ),

            _buildDetailRow(
              'Total processing time',

              '${result.totalProcessingTimeMs} ms',
            ),

            const Divider(),

            const Text(
              'Cross-Pose Similarity',

              style: TextStyle(
                fontWeight: FontWeight.bold,

                fontSize: 16,
              ),
            ),

            const SizedBox(height: 10),

            ...result.poseSimilarities.entries.map(
                  (entry) => Padding(
                padding:
                const EdgeInsets.only(bottom: 10),

                child: Column(
                  children: [

                    _buildDetailRow(
                      entry.key.toUpperCase(),

                      entry.value.toStringAsFixed(4),
                    ),

                    LinearProgressIndicator(
                      value: entry.value
                          .clamp(0.0, 1.0)
                          .toDouble(),

                      minHeight: 7,

                      borderRadius:
                      BorderRadius.circular(5),
                    ),
                  ],
                ),
              ),
            ),

            _buildDetailRow(
              'Average similarity',

              result.averageSimilarity
                  .toStringAsFixed(4),
            ),

            const Divider(),

            _buildDetailRow(
              'Storage',

              _isSaved
                  ? 'Central server'
                  : 'Temporary memory',
            ),

            _buildDetailRow(
              'Registration status',

              _isSaved
                  ? (_centralRegistrationResult?.registrationStatus ?? 'Unknown')
                  : 'Not saved',
            ),

            _buildDetailRow(
              'Identity verification',

              'Not verified',
            ),

            _buildDetailRow(
              'Liveness',

              'Not verified',
            ),
          ],
        ),
      ),
    );
  }

  // ==================================================
  // START ENROLLMENT BUTTON
  // ==================================================

  Widget _buildStartButton() {
    final disabled = _isLoading ||
        _isProcessing ||
        _isEnrolling ||
        _isCompleted ||
        _isSaving ||
        _isCheckingEmployee ||
        !_isActive ||
        _isViewingReport ||
        _cameraController?.value.isInitialized
            != true;

    return ElevatedButton.icon(
      onPressed: disabled
          ? null
          : _startEnrollment,

      icon: _isCheckingEmployee
          ? const SizedBox(
        width: 20,
        height: 20,

        child: CircularProgressIndicator(
          strokeWidth: 2,
        ),
      )
          : Icon(
        _isCompleted
            ? Icons.check_circle
            : Icons.face_retouching_natural,
      ),

      label: Text(
        _isCheckingEmployee
            ? 'CHECKING EMPLOYEE...'
            : _isCompleted
            ? 'CAPTURE COMPLETED'
            : _isEnrolling
            ? 'CAPTURING FACE...'
            : 'START ENROLLMENT',
      ),

      style: ElevatedButton.styleFrom(
        backgroundColor: AppTheme.primaryColor,

        foregroundColor: Colors.white,

        minimumSize: const Size(
          double.infinity,
          55,
        ),
      ),
    );
  }

  // ==================================================
  // SAVE BUTTON
  // ==================================================

  Widget _buildSaveButton() {
    return ElevatedButton.icon(
      onPressed: _isSaving ||
          _isSaved ||
          _isProcessing ||
          _isViewingReport ||
          !_isActive
          ? null
          : _saveEnrollment,

      icon: _isSaving
          ? const SizedBox(
        width: 20,
        height: 20,

        child: CircularProgressIndicator(
          strokeWidth: 2,
        ),
      )
          : Icon(
        _isSaved
            ? Icons.check_circle
            : Icons.save_outlined,
      ),

      label: Text(
        _isSaving
            ? 'SUBMITTING REGISTRATION...'
            : _isSaved
            ? 'REGISTRATION SAVED'
            : (_pendingRegistrationRequest != null ? 'RETRY REGISTRATION' : 'SAVE REGISTRATION'),
      ),

      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.green.shade700,

        foregroundColor: Colors.white,

        minimumSize: const Size(
          double.infinity,
          55,
        ),
      ),
    );
  }

  // ==================================================
  // REPORT BUTTON
  // ==================================================

  Widget _buildReportButton() {
    return ElevatedButton.icon(
      onPressed: _isProcessing ||
          _isSaving ||
          _isViewingReport
          ? null
          : _viewBiometricReport,

      icon: const Icon(
        Icons.analytics_outlined,
      ),

      label: const Text(
        'VIEW BIOMETRIC REPORT',
      ),

      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.blue.shade700,

        foregroundColor: Colors.white,

        minimumSize: const Size(
          double.infinity,
          55,
        ),
      ),
    );
  }

  // ==================================================
  // REUSABLE DETAIL ROW
  // ==================================================

  Widget _buildDetailRow(
      String label,
      String value,
      ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 5,
      ),

      child: Row(
        children: [

          Expanded(
            child: Text(
              label,

              style: const TextStyle(
                fontSize: 13,
              ),
            ),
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
