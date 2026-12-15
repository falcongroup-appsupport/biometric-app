import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import 'package:falcon_biometrics/core/theme/app_theme.dart';

import 'package:falcon_biometrics/features/attendance/models/attendance_type.dart';

import 'package:falcon_biometrics/features/camera/services/camera_service.dart';

import 'package:falcon_biometrics/features/camera/widgets/face_guide_painter.dart';

import 'package:falcon_biometrics/features/face_detection/services/face_detection_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with WidgetsBindingObserver {

  // ==========================================
  // 1. SERVICES
  // ==========================================

  final CameraService _cameraService =
  CameraService();

  final FaceDetectionService _faceDetectionService =
  FaceDetectionService();

  // ==========================================
  // 2. STATE VARIABLES
  // ==========================================

  CameraController? _cameraController;

  bool _isLoading = true;
  bool _isProcessing = false;
  bool _isFaceDetected = false;
  bool _isActive = true;
  bool _isDisposed = false;

  String? _errorMessage;

  String _faceMessage =
      'Position your face inside the camera';

  Future<void>? _frameTask;

  Future<void> _cameraOperation = Future.value();

  DateTime _lastProcessedFrame =
  DateTime.fromMillisecondsSinceEpoch(0);

  DateTime? _lastValidDetection;

  Timer? _faceExpiryTimer;

  // ==========================================
  // 3. INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _scheduleCameraUpdate();

    _faceExpiryTimer = Timer.periodic(
      const Duration(milliseconds: 500),
          (_) {
        final lastDetection = _lastValidDetection;

        if (mounted &&
            _isFaceDetected &&
            lastDetection != null &&
            DateTime.now()
                .difference(lastDetection)
                .inMilliseconds > 1500) {
          setState(() {
            _isFaceDetected = false;
            _faceMessage = 'Waiting for face detection';
          });
        }
      },
    );
  }

  // Serialize camera operations
  void _scheduleCameraUpdate() {
    _cameraOperation = _cameraOperation.then((_) async {
      try {
        if (_isDisposed || !_isActive) {
          await _releaseCamera();
        } else if (_cameraController == null) {
          await _initializeCamera();
        }
      } catch (error) {
        debugPrint('Camera operation error: $error');
      }
    });
  }

  // ==========================================
  // 4. INITIALIZE FRONT CAMERA
  // ==========================================

  Future<void> _initializeCamera() async {
    if (!mounted || !_isActive || _isDisposed) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    CameraController? controller;

    try {
      controller =
      await _cameraService.initializeCamera();

      if (!mounted || !_isActive || _isDisposed) {
        await controller.dispose();
        return;
      }

      final activeController = controller;

      _cameraController = activeController;

      await activeController.startImageStream(
            (image) {
          _onCameraFrame(image, activeController);
        },
      );

      if (!mounted || !_isActive || _isDisposed) {
        await _releaseCamera();
        return;
      }

      setState(() {
        _isLoading = false;
      });

    } catch (error) {
      if (_cameraController == controller) {
        _cameraController = null;
      }

      if (controller != null) {
        try {
          await controller.dispose();
        } catch (_) {}
      }

      if (!mounted || _isDisposed) return;

      setState(() {
        _isLoading = false;
        _errorMessage = error.toString();
      });
    }
  }

  // ==========================================
  // 5. RECEIVE CAMERA FRAMES
  // ==========================================

  void _onCameraFrame(
      CameraImage image,
      CameraController controller,
      ) {
    if (_isProcessing ||
        !_isActive ||
        _isDisposed ||
        !mounted ||
        _cameraController != controller) {
      return;
    }

    final now = DateTime.now();

    // Process approximately 5 frames per second.
    if (now
        .difference(_lastProcessedFrame)
        .inMilliseconds < 200) {
      return;
    }

    _lastProcessedFrame = now;
    _isProcessing = true;

    _frameTask = _processCameraFrame(
      image,
      controller,
    );
  }

  // ==========================================
  // 6. AUTOMATIC FACE DETECTION
  // ==========================================

  Future<void> _processCameraFrame(
      CameraImage image,
      CameraController controller,
      ) async {
    try {
      final result =
      await _faceDetectionService.detectCameraFrame(
        image,
        controller,
      );

      if (!mounted ||
          !_isActive ||
          _isDisposed ||
          _cameraController != controller) {
        return;
      }

      if (result.isValid) {
        _lastValidDetection = DateTime.now();
      } else {
        _lastValidDetection = null;
      }

      if (_isFaceDetected != result.isValid ||
          _faceMessage != result.message) {
        setState(() {
          _isFaceDetected = result.isValid;
          _faceMessage = result.message;
        });
      }

    } catch (error) {
      debugPrint('Face detection error: $error');

      if (!mounted || !_isActive || _isDisposed) {
        return;
      }

      setState(() {
        _isFaceDetected = false;
        _faceMessage = 'Face detection failed';
      });

    } finally {
      _isProcessing = false;
    }
  }

  // ==========================================
  // 7. CHECK IN / CHECK OUT
  // ==========================================

  void _submitAttendance(
      AttendanceType attendanceType,
      ) {
    final lastDetection = _lastValidDetection;

    if (!_isFaceDetected ||
        !_isActive ||
        lastDetection == null ||
        DateTime.now()
            .difference(lastDetection)
            .inMilliseconds > 1500) {
      return;
    }

    final isCheckIn =
        attendanceType == AttendanceType.checkIn;

    // Testing only.
    // Recognition, liveness, GPS and API will
    // be connected in upcoming modules.

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: isCheckIn
              ? AppTheme.checkInColor
              : AppTheme.checkOutColor,

          content: Text(
            isCheckIn
                ? 'Check-in face detection passed. '
                'Attendance not recorded.'
                : 'Check-out face detection passed. '
                'Attendance not recorded.',
          ),
        ),
      );
  }

  // ==========================================
  // 8. RELEASE CAMERA
  // ==========================================

  Future<void> _releaseCamera() async {
    final controller = _cameraController;

    _cameraController = null;

    if (controller == null) return;

    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } catch (error) {
      debugPrint('Stop stream error: $error');
    }

    try {
      await _frameTask;
    } finally {
      await controller.dispose();
    }
  }

  // ==========================================
  // 9. APPLICATION LIFECYCLE
  // ==========================================

  @override
  void didChangeAppLifecycleState(
      AppLifecycleState state,
      ) {
    if (state == AppLifecycleState.resumed) {
      _isActive = true;
      _scheduleCameraUpdate();

    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {

      _isActive = false;
      _lastValidDetection = null;

      if (mounted) {
        setState(() {
          _isFaceDetected = false;
          _faceMessage = 'Waiting for camera';
        });
      }

      _scheduleCameraUpdate();
    }
  }

  // ==========================================
  // 10. RESOURCE CLEANUP
  // ==========================================

  @override
  void dispose() {
    _isDisposed = true;
    _isActive = false;

    _faceExpiryTimer?.cancel();

    WidgetsBinding.instance.removeObserver(this);

    _cameraOperation = _cameraOperation.then((_) async {
      try {
        await _releaseCamera();
      } finally {
        await _faceDetectionService.dispose();
      }
    });

    super.dispose();
  }

  // ==========================================
  // 11. MAIN SCREEN UI
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final canSubmit =
        _isFaceDetected &&
            _isActive &&
            !_isLoading &&
            _errorMessage == null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Falcon Biometrics'),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.stretch,

            children: [
              const Text(
                'FALCON GROUP',

                textAlign: TextAlign.center,

                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 6),

              const Text(
                'Biometric Attendance System',

                textAlign: TextAlign.center,

                style: TextStyle(
                  fontSize: 15,
                  color: Colors.grey,
                ),
              ),

              const SizedBox(height: 20),

              // Automatic live camera
              SizedBox(
                height: 340,
                child: _buildCameraPreview(),
              ),

              const SizedBox(height: 16),

              // Face detection status
              Icon(
                _isFaceDetected
                    ? Icons.check_circle
                    : Icons.face_retouching_natural,

                size: 36,

                color: _isFaceDetected
                    ? Colors.green
                    : Colors.grey,
              ),

              const SizedBox(height: 8),

              Text(
                _faceMessage,

                textAlign: TextAlign.center,

                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,

                  color: _isFaceDetected
                      ? Colors.green
                      : Colors.grey,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                canSubmit
                    ? 'Ready for attendance testing'
                    : 'Waiting for face detection',

                textAlign: TextAlign.center,

                style: const TextStyle(
                  color: Colors.grey,
                ),
              ),

              const SizedBox(height: 24),

              // CHECK IN and CHECK OUT buttons
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: canSubmit
                          ? () => _submitAttendance(
                        AttendanceType.checkIn,
                      )
                          : null,

                      icon: const Icon(Icons.login),

                      label: const Text('CHECK IN'),

                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                        AppTheme.checkInColor,

                        foregroundColor: Colors.white,

                        minimumSize: const Size(0, 65),
                      ),
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: canSubmit
                          ? () => _submitAttendance(
                        AttendanceType.checkOut,
                      )
                          : null,

                      icon: const Icon(Icons.logout),

                      label: const Text('CHECK OUT'),

                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                        AppTheme.checkOutColor,

                        foregroundColor: Colors.white,

                        minimumSize: const Size(0, 65),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              const Text(
                'Automatic Face Detection',

                textAlign: TextAlign.center,

                style: TextStyle(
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
  // 12. CAMERA PREVIEW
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
          mainAxisAlignment:
          MainAxisAlignment.center,

          children: [
            const Icon(
              Icons.error_outline,
              color: Colors.red,
              size: 45,
            ),

            const SizedBox(height: 12),

            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 12),

            ElevatedButton(
              onPressed: _scheduleCameraUpdate,
              child: const Text('RETRY CAMERA'),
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

            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: FaceGuidePainter(
                    isFaceDetected: _isFaceDetected,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}