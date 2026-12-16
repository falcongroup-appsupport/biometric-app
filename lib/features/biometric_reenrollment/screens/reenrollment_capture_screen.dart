import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../camera/services/camera_service.dart';
import '../../camera/services/ios_frame_capture_service.dart';
import '../../camera/widgets/face_guide_painter.dart';

import '../../face_enrollment/models/face_pose.dart';
import '../../face_enrollment/models/face_capture_result.dart';
import '../../face_enrollment/services/face_enrollment_service.dart';

import '../models/biometric_status.dart';
import '../models/reenrollment_request.dart';
import '../services/biometric_reenrollment_service.dart';

class ReenrollmentCaptureScreen extends StatefulWidget {
  final BiometricStatus employee;

  const ReenrollmentCaptureScreen({
    super.key,
    required this.employee,
  });

  @override
  State<ReenrollmentCaptureScreen> createState() =>
      _ReenrollmentCaptureScreenState();
}

class _ReenrollmentCaptureScreenState
    extends State<ReenrollmentCaptureScreen>
    with WidgetsBindingObserver {

  final CameraService _cameraService =
  CameraService();

  final _iosFrameCapture = IosFrameCaptureService();

  final FaceEnrollmentService _enrollmentService =
  FaceEnrollmentService();

  final BiometricReenrollmentService _reenrollmentService =
  BiometricReenrollmentService();

  CameraController? _controller;

  final List<FacePose> _poses = [
    FacePose.front,
    FacePose.right,
    FacePose.left,
  ];

  final List<FaceCaptureResult> _captures = [];

  int _currentPoseIndex = 0;

  bool _isInitializing = true;
  bool _isCapturing = false;
  bool _isUploading = false;
  bool _isCameraReady = false;
  bool _isServiceReady = false;
  bool _isDisposed = false;
  bool _isActive = true;
  bool _uploadUncertain = false;

  String? _errorMessage;

  Future<void> _queue = Future.value();

  bool get _isCompleted =>
      _captures.length == _poses.length;

  bool get _isBusy =>
      _isInitializing ||
          _isCapturing ||
          _isUploading;

  FacePose get _currentPose =>
      _poses[_currentPoseIndex.clamp(0, 2).toInt()];

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _enqueue(_initialize);
  }

  Future<void> _enqueue(
      Future<void> Function() operation,
      ) {
    final task = _queue.then((_) => operation());

    _queue = task.then<void>(
          (_) {},
      onError: (Object error, StackTrace stack) {},
    );

    return task;
  }

  void _update(VoidCallback callback) {
    if (mounted && !_isDisposed) {
      setState(callback);
    }
  }

  Future<void> _initialize() async {
    if (_isDisposed || !_isActive) return;

    _update(() {
      _isInitializing = true;
      _errorMessage = null;
    });

    try {
      final status = await _reenrollmentService.getStatus(
        widget.employee.employeeId,
      );

      if (!status.canReenroll) {
        throw StateError(
          'Employee is not eligible for re-enrollment',
        );
      }

      if (_isDisposed || !_isActive) return;

      if (!_isServiceReady) {
        await _enrollmentService.initialize();
        _isServiceReady = true;
      }

      if (_isDisposed || !_isActive) return;

      await _initializeCamera();

    } catch (error) {
      _update(() {
        _errorMessage = error.toString();
      });
    } finally {
      _update(() {
        _isInitializing = false;
      });
    }
  }

  // ==========================================
  // CAMERA INITIALIZATION
  // ==========================================

  Future<void> _initializeCamera() async {
    if (_isDisposed || !_isActive) return;

    if (_controller?.value.isInitialized == true) {
      return;
    }

    final controller =
    await _cameraService.initializeCamera();

    if (_isDisposed || !_isActive) {
      await controller.dispose();
      return;
    }

    _controller = controller;

    _update(() {
      _isCameraReady = true;
      _errorMessage = null;
    });
  }

  // ==========================================
  // RELEASE CAMERA
  // ==========================================

  Future<void> _releaseCamera() async {
    final controller = _controller;

    _controller = null;

    _update(() {
      _isCameraReady = false;
    });

    if (controller != null) {
      await controller.dispose();
    }
  }

  // ==========================================
  // APPLICATION LIFECYCLE
  // ==========================================

  @override
  void didChangeAppLifecycleState(
      AppLifecycleState state,
      ) {
    if (_isDisposed) return;

    if (state == AppLifecycleState.resumed) {
      _isActive = true;

      if (!_isCompleted) {
        _enqueue(_initialize);
      }

    } else if (
    state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {

      _isActive = false;

      _enqueue(_releaseCamera);
    }
  }

  // ==========================================
  // CAPTURE CURRENT FACE POSE
  // ==========================================

  Future<void> _capturePose() async {
    if (_isBusy ||
        !_isActive ||
        !_isCameraReady ||
        _isCompleted ||
        _isDisposed) {
      return;
    }

    _update(() {
      _isCapturing = true;
      _errorMessage = null;
    });

    await _enqueue(() async {
      String? imagePath;

      try {
        final controller = _controller;

        if (_isDisposed ||
            !_isActive ||
            controller == null ||
            !controller.value.isInitialized) {
          return;
        }

        final pose = _currentPose;

        final FaceCaptureResult result;
        if (Platform.isIOS) {
          final frame = await _iosFrameCapture.capture(controller);
          if (_isDisposed || !_isActive) return;
          result = await _enrollmentService.captureTemplateFromFrame(
            frame,
            pose,
          );
        } else {
          final image = await controller.takePicture();
          imagePath = image.path;
          result = await _enrollmentService.captureTemplate(
            imagePath,
            pose,
          );
        }

        if (_isDisposed || !_isActive) return;

        if (result.pose != pose ||
            result.embedding.length != 128) {
          throw StateError(
            'Invalid face capture result',
          );
        }

        _update(() {
          _captures.add(result);
          _currentPoseIndex++;
        });

        if (_isCompleted) {
          await _releaseCamera();
        }

      } catch (error, stack) {
        if (Platform.isIOS) {
          debugPrint('[IOS REENROLLMENT] Capture failed: $error\n$stack');
        }
        _update(() {
          _errorMessage = error.toString();
        });

      } finally {
        if (imagePath != null) {
          try {
            final file = File(imagePath);

            if (await file.exists()) {
              await file.delete();
            }
          } catch (_) {
            // Temporary file cleanup failed.
          }
        }

        _update(() {
          _isCapturing = false;
        });
      }
    });
  }

  // ==========================================
  // RESET CAPTURE SESSION
  // ==========================================

  Future<void> _restartCapture() async {
    if (_isBusy || _uploadUncertain) return;

    _update(() {
      _captures.clear();
      _currentPoseIndex = 0;
      _errorMessage = null;
      _isInitializing = true;
    });

    await _enqueue(_initialize);
  }

  // ==========================================
  // CHECK STATUS AFTER UNCERTAIN UPLOAD
  // ==========================================

  Future<void> _checkUploadStatus() async {
    if (_isBusy) return;

    _update(() {
      _isUploading = true;
      _errorMessage = null;
    });

    try {
      final status =
      await _reenrollmentService.getStatus(
        widget.employee.employeeId,
      );

      if (!mounted || _isDisposed) return;

      if (status.biometricCompleted) {
        Navigator.pop(context, true);
        return;
      }

      if (status.canReenroll) {
        _update(() {
          _uploadUncertain = false;
          _errorMessage =
          'No templates found. You may retry.';
        });
      } else {
        _update(() {
          _errorMessage =
          'Employee status has changed. '
              'Return to Employee Biometrics.';
        });
      }

    } catch (error) {
      _update(() {
        _errorMessage = error.toString();
      });

    } finally {
      _update(() {
        _isUploading = false;
      });
    }
  }

  // ==========================================
  // UPLOAD EXISTING EMPLOYEE BIOMETRICS
  // ==========================================

  Future<void> _uploadBiometrics() async {
    if (_isBusy ||
        !_isCompleted ||
        _uploadUncertain ||
        _isDisposed) {
      return;
    }

    final request = ReenrollmentRequest(
      captures: List.of(_captures),
    );

    if (!request.isValid) {
      _update(() {
        _errorMessage =
        'Invalid biometric templates. '
            'Please capture again.';
      });

      return;
    }

    _update(() {
      _isUploading = true;
      _errorMessage = null;
    });

    try {
      final result =
      await _reenrollmentService.reenrollEmployee(
        employeeId: widget.employee.employeeId,
        request: request,
      );

      if (!mounted || _isDisposed) return;

      if (!result.biometricCompleted) {
        throw StateError(
          'Biometric enrollment was not completed',
        );
      }

      _captures.clear();

      Navigator.pop(context, true);

    } catch (error) {
      _update(() {
        _uploadUncertain = true;
        _errorMessage = error.toString();
      });

    } finally {
      _update(() {
        _isUploading = false;
      });
    }
  }

  // ==========================================
  // POSE INSTRUCTIONS
  // ==========================================

  String _getPoseInstruction() {
    switch (_currentPose) {
      case FacePose.front:
        return 'Look naturally towards the screen';

      case FacePose.right:
        return 'Turn your face slightly to the right';

      case FacePose.left:
        return 'Turn your face slightly to the left';
    }
  }

  // ==========================================
  // EMPLOYEE DETAILS
  // ==========================================

  Widget _buildEmployeeDetails() {
    return Card(
      child: ListTile(
        leading: const CircleAvatar(
          child: Icon(Icons.person),
        ),

        title: Text(widget.employee.fullName),

        subtitle: Text(
          widget.employee.employeeCode,
        ),

        trailing: const Icon(
          Icons.verified_user_outlined,
        ),
      ),
    );
  }

  // ==========================================
  // POSE PROGRESS
  // ==========================================

  Widget _buildPoseProgress() {
    return Row(
      children: _poses.map((pose) {
        final completed = _captures.any(
              (capture) => capture.pose == pose,
        );

        final current =
            !_isCompleted && pose == _currentPose;

        final color = completed
            ? Colors.green
            : current
            ? Colors.blue
            : Colors.grey;

        return Expanded(
          child: Column(
            children: [
              Icon(
                completed
                    ? Icons.check_circle
                    : Icons.face,
                color: color,
                size: 32,
              ),

              const SizedBox(height: 6),

              Text(
                pose.name.toUpperCase(),
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ==========================================
  // CAMERA PREVIEW
  // ==========================================

  Widget _buildCameraPreview() {
    final controller = _controller;

    if (!_isCameraReady ||
        controller == null ||
        !controller.value.isInitialized) {

      return Container(
        height: 280,
        color: Colors.black12,

        child: Center(
          child: _isInitializing
              ? const CircularProgressIndicator()
              : const Text('Camera unavailable'),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),

      child: AspectRatio(
        aspectRatio: 3 / 4,

        child: Stack(
          fit: StackFit.expand,

          children: [
            CameraPreview(controller),

            IgnorePointer(
              child: CustomPaint(
                painter: FaceGuidePainter(
                  isFaceDetected: false,
                ),
              ),
            ),

            if (_isCapturing)
              Container(
                color: Colors.black45,

                child: const Center(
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

  // ==========================================
  // COMPLETED CAPTURE CARD
  // ==========================================

  Widget _buildCompletedCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          children: [
            const Icon(
              Icons.check_circle,
              size: 64,
              color: Colors.green,
            ),

            const SizedBox(height: 16),

            const Text(
              'Face Capture Completed',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            const Text('Face templates: 3 / 3'),

            const Text('Features per template: 128'),

            const Text('Total features: 384'),

            const SizedBox(height: 12),

            Text(
              'Employee: ${widget.employee.employeeCode}',
            ),

            const Text(
              'Existing employee ID will be preserved.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isBusy,

      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Biometric Re-enrollment',
          ),
        ),

        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),

            children: [
              _buildEmployeeDetails(),

              const SizedBox(height: 20),

              LinearProgressIndicator(
                value: _captures.length / 3,
              ),

              const SizedBox(height: 16),

              _buildPoseProgress(),

              const SizedBox(height: 20),

              if (!_isCompleted) ...[
                Text(
                  _getPoseInstruction(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 12),

                _buildCameraPreview(),

                const SizedBox(height: 16),

                FilledButton.icon(
                  onPressed: _isBusy ||
                      !_isCameraReady ||
                      !_isActive
                      ? null
                      : _capturePose,

                  icon: const Icon(
                    Icons.camera_alt,
                  ),

                  label: Text(
                    _isCapturing
                        ? 'PROCESSING...'
                        : 'CAPTURE '
                        '${_currentPose.name.toUpperCase()}',
                  ),
                ),

                if (!_isCameraReady &&
                    !_isInitializing)
                  OutlinedButton(
                    onPressed: _isBusy
                        ? null
                        : () => _enqueue(_initialize),

                    child: const Text(
                      'RETRY CAMERA',
                    ),
                  ),

              ] else ...[
                _buildCompletedCard(),

                const SizedBox(height: 16),

                if (_uploadUncertain)
                  FilledButton(
                    onPressed: _isBusy
                        ? null
                        : _checkUploadStatus,

                    child: const Text(
                      'CHECK SERVER STATUS',
                    ),
                  )
                else
                  FilledButton.icon(
                    onPressed: _isBusy
                        ? null
                        : _uploadBiometrics,

                    icon: const Icon(
                      Icons.cloud_upload,
                    ),

                    label: Text(
                      _isUploading
                          ? 'UPLOADING...'
                          : 'SAVE BIOMETRICS',
                    ),
                  ),
              ],

              const SizedBox(height: 12),

              OutlinedButton.icon(
                onPressed: _isBusy ||
                    _uploadUncertain
                    ? null
                    : _restartCapture,

                icon: const Icon(Icons.refresh),

                label: const Text(
                  'RESTART CAPTURE',
                ),
              ),

              if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.all(12),

                  child: Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,

                    style: const TextStyle(
                      color: Colors.red,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // DISPOSE
  // ==========================================

  @override
  void dispose() {
    _isDisposed = true;
    _isActive = false;

    WidgetsBinding.instance.removeObserver(this);

    _captures.clear();

    _enqueue(() async {
      try {
        await _releaseCamera();
      } finally {
        await _enrollmentService.dispose();
      }
    });

    super.dispose();
  }
}