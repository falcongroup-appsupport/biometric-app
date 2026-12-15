import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import 'package:falcon_biometrics/core/theme/app_theme.dart';
import 'package:falcon_biometrics/features/attendance/models/attendance_type.dart';
import 'package:falcon_biometrics/features/camera/services/camera_service.dart';
import 'package:falcon_biometrics/features/camera/widgets/face_guide_painter.dart';
import 'package:falcon_biometrics/features/face_detection/services/face_detection_service.dart';

class AttendanceScreen extends StatefulWidget {
  final AttendanceType attendanceType;

  const AttendanceScreen({
    super.key,
    required this.attendanceType,
  });

  @override
  State<AttendanceScreen> createState() =>
      _AttendanceScreenState();
}

class _AttendanceScreenState
    extends State<AttendanceScreen>
    with WidgetsBindingObserver {

  // ==========================================
  // 1. SERVICES
  // ==========================================

  final CameraService _cameraService =
  CameraService();

  final FaceDetectionService _faceDetectionService =
  FaceDetectionService();

  // ==========================================
  // 2. STATE VARIABLES (STEP B)
  // ==========================================

  CameraController? _cameraController;

  bool _isLoading = true;
  bool _isInitializing = false;
  bool _isActive = true;
  bool _isScanning = false;

  bool? _isFaceValid;

  String? _errorMessage;

  String _faceMessage =
      'Position your face inside the oval';

  Future<void>? _scanTask;

  Future<void> _cameraRelease = Future.value();

  // ==========================================
  // 3. INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    if (_isInitializing ||
        !_isActive ||
        !mounted ||
        _cameraController != null) {
      return;
    }

    _isInitializing = true;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _cameraRelease;

      if (!mounted || !_isActive) return;

      final controller =
      await _cameraService.initializeCamera();

      if (!mounted || !_isActive) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
        _isLoading = false;
      });

    } on CameraException catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage =
        'Camera error: '
            '${error.description ?? error.code}';

        _isLoading = false;
      });

    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = error.toString();
        _isLoading = false;
      });

    } finally {
      _isInitializing = false;
    }
  }

  // ==========================================
  // 4. FACE SCANNING (STEP C)
  // ==========================================

  void _scanFace() {
    if (_isScanning || !_isActive) return;

    _scanTask = _performFaceScan();
  }

  Future<void> _performFaceScan() async {
    final controller = _cameraController;

    if (controller == null ||
        !controller.value.isInitialized ||
        controller.value.isTakingPicture) {
      return;
    }

    setState(() {
      _isScanning = true;
      _isFaceValid = null;
      _faceMessage = 'Detecting face...';
    });

    XFile? capturedImage;

    try {
      capturedImage =
      await controller.takePicture();

      final result =
      await _faceDetectionService.detectFace(
        capturedImage.path,
      );

      if (!mounted ||
          !_isActive ||
          _cameraController != controller) {
        return;
      }

      setState(() {
        _isFaceValid = result.isValid;
        _faceMessage = result.message;
      });

    } catch (error) {
      debugPrint('Face detection error: $error');

      if (!mounted || !_isActive) return;

      setState(() {
        _isFaceValid = false;
        _faceMessage =
        'Face detection failed. Please retry.';
      });

    } finally {
      if (capturedImage != null) {
        try {
          await File(capturedImage.path).delete();
        } catch (error) {
          debugPrint(
            'Temporary image cleanup failed: $error',
          );
        }
      }

      if (mounted) {
        setState(() {
          _isScanning = false;
        });
      }
    }
  }

  // ==========================================
  // 5. CAMERA RELEASE
  // ==========================================

  Future<void> _releaseCamera() {
    final controller = _cameraController;

    _cameraController = null;

    if (controller == null) {
      return _cameraRelease;
    }

    final pendingScan = _scanTask;

    _cameraRelease = _cameraRelease.then((_) async {
      try {
        await pendingScan;
        await controller.dispose();
      } catch (error) {
        debugPrint('Camera release error: $error');
      }
    });

    return _cameraRelease;
  }

  // ==========================================
  // 6. APPLICATION LIFECYCLE
  // ==========================================

  @override
  void didChangeAppLifecycleState(
      AppLifecycleState state,
      ) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {

      _isActive = false;

      _releaseCamera();

      if (mounted) {
        setState(() {
          _isFaceValid = null;
          _faceMessage =
          'Position your face inside the oval';
        });
      }

    } else if (state == AppLifecycleState.resumed) {

      _isActive = true;

      if (_cameraController == null) {
        _initializeCamera();
      }
    }
  }

  // ==========================================
  // 7. RESOURCE CLEANUP (STEP F)
  // ==========================================

  Future<void> _disposeResources() async {
    await _releaseCamera();
    await _scanTask;
    await _faceDetectionService.dispose();
  }

  @override
  void dispose() {
    _isActive = false;

    WidgetsBinding.instance.removeObserver(this);

    _disposeResources();

    super.dispose();
  }

  // ==========================================
  // 8. ATTENDANCE SCREEN UI
  // ==========================================

  @override
  Widget build(BuildContext context) {

    final isCheckIn =
        widget.attendanceType ==
            AttendanceType.checkIn;

    final attendanceColor = isCheckIn
        ? AppTheme.checkInColor
        : AppTheme.checkOutColor;

    return Scaffold(

      appBar: AppBar(
        title: Text(widget.attendanceType.label),
      ),

      body: SafeArea(

        child: Padding(

          padding: const EdgeInsets.all(16),

          child: Column(

            crossAxisAlignment:
            CrossAxisAlignment.stretch,

            children: [

              // Attendance type header

              Container(

                padding: const EdgeInsets.all(16),

                decoration: BoxDecoration(
                  color: attendanceColor,
                  borderRadius:
                  BorderRadius.circular(12),
                ),

                child: Text(
                  widget.attendanceType.label,

                  textAlign: TextAlign.center,

                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Live camera

              Expanded(
                child: _buildCameraPreview(),
              ),

              const SizedBox(height: 20),

              // Face status icon

              Icon(
                _isFaceValid == null
                    ? Icons.face_retouching_natural
                    : _isFaceValid == true
                    ? Icons.check_circle
                    : Icons.error_outline,

                size: 32,

                color: _isFaceValid == null
                    ? Colors.grey
                    : _isFaceValid == true
                    ? Colors.green
                    : Colors.red,
              ),

              const SizedBox(height: 8),

              // Face status message (STEP E)

              Text(
                _faceMessage,

                textAlign: TextAlign.center,

                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,

                  color: _isFaceValid == null
                      ? Colors.grey
                      : _isFaceValid == true
                      ? Colors.green
                      : Colors.red,
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'Look directly at the camera',

                textAlign: TextAlign.center,

                style: TextStyle(
                  color: Colors.grey,
                ),
              ),

              const SizedBox(height: 20),

              // Scan face button (STEP D)

              ElevatedButton.icon(

                onPressed: _isScanning ||
                    _isLoading ||
                    !_isActive ||
                    _cameraController
                        ?.value.isInitialized !=
                        true
                    ? null
                    : _scanFace,

                icon: _isScanning

                    ? const SizedBox(
                  width: 20,
                  height: 20,

                  child:
                  CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )

                    : const Icon(
                  Icons.face_retouching_natural,
                ),

                label: Text(
                  _isScanning
                      ? 'SCANNING...'
                      : 'SCAN FACE',
                ),

                style: ElevatedButton.styleFrom(
                  backgroundColor: attendanceColor,
                  foregroundColor: Colors.white,
                ),
              ),

              const SizedBox(height: 12),

              const Text(
                'Face detection testing mode',

                textAlign: TextAlign.center,

                style: TextStyle(
                  color: Colors.orange,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // 9. CAMERA PREVIEW WIDGET
  // ==========================================

  Widget _buildCameraPreview() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              size: 60,
              color: Colors.red,
            ),

            const SizedBox(height: 16),

            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 16),

            ElevatedButton(
              onPressed: _initializeCamera,
              child: const Text('RETRY'),
            ),
          ],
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

            // Face guide painter
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: FaceGuidePainter(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}