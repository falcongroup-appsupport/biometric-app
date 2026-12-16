import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../camera/services/camera_service.dart';
import '../../camera/services/ios_frame_capture_service.dart';
import '../../camera/widgets/face_guide_painter.dart';

import '../../../core/network/api_exception.dart';
import '../models/central_recognition_result.dart';
import '../services/central_recognition_service.dart';

class FaceRecognitionScreen extends StatefulWidget {
  const FaceRecognitionScreen({
    super.key,
  });

  @override
  State<FaceRecognitionScreen> createState() =>
      _FaceRecognitionScreenState();
}

class _FaceRecognitionScreenState
    extends State<FaceRecognitionScreen>
    with WidgetsBindingObserver {

  final CameraService _cameraService =
  CameraService();

  final _iosFrameCapture = IosFrameCaptureService();

  final CentralRecognitionService
  _recognitionService =
  CentralRecognitionService();

  CameraController? _cameraController;

  CentralRecognitionResult? _result;

  Timer? _recognitionTimer;

  Future<void>? _recognitionTask;

  Future<void> _cameraOperation = Future.value();

  bool _isLoading = true;

  bool _isProcessing = false;

  bool _isScanning = false;

  bool _isActive = true;

  bool _isDisposed = false;

  String? _errorMessage;

  String _message = 'Initializing recognition...';

  int _scanGeneration = 0;

  bool get _canUpdate =>
      mounted && !_isDisposed;

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _scheduleCameraUpdate();
  }

  // ==========================================
  // CAMERA OPERATIONS
  // ==========================================

  void _scheduleCameraUpdate() {
    _cameraOperation = _cameraOperation.then(
          (_) async {
        try {
          if (_isDisposed || !_isActive) {
            await _releaseCamera();

          } else if (_cameraController == null) {
            await _initializeCamera();
          }

        } catch (error) {
          if (!_canUpdate) return;

          setState(() {
            _isLoading = false;

            _errorMessage = error.toString();
          });
        }
      },
    );
  }

  Future<void> _initializeCamera() async {
    if (!_canUpdate || !_isActive) return;

    setState(() {
      _isLoading = true;

      _errorMessage = null;

      _message = 'Initializing recognition...';
    });

    CameraController? controller;

    try {
      await _recognitionService.initialize();

      if (!_canUpdate || !_isActive) return;

      controller =
      await _cameraService.initializeCamera();

      if (!_canUpdate || !_isActive) {
        await controller.dispose();

        return;
      }

      setState(() {
        _cameraController = controller;

        _isLoading = false;

        _message = 'Press START RECOGNITION to scan';
      });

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

  // ==========================================
  // START AUTOMATIC RECOGNITION
  // ==========================================

  void _startRecognition() {
    if (!_canUpdate ||
        !_isActive ||
        _isLoading ||
        _isProcessing ||
        _isScanning ||
        _cameraController?.value.isInitialized
            != true) {
      return;
    }

    _recognitionTimer?.cancel();

    _scanGeneration++;

    setState(() {
      _isScanning = true;

      _result = null;

      _message = 'Look at the camera';
    });

    _recognitionTimer = Timer.periodic(
      const Duration(seconds: 2),

          (_) {
        if (!_isProcessing &&
            _isScanning &&
            _isActive &&
            !_isDisposed) {

          _recognitionTask = _recognizeFace();
        }
      },
    );
  }

  // ==========================================
  // CAPTURE AND RECOGNIZE
  // ==========================================

  Future<void> _recognizeFace() async {
    final controller = _cameraController;

    if (controller == null ||
        !controller.value.isInitialized ||
        controller.value.isTakingPicture ||
        _isProcessing ||
        !_isScanning ||
        !_isActive ||
        _isDisposed) {
      return;
    }

    final generation = _scanGeneration;

    _isProcessing = true;

    XFile? image;

    if (_canUpdate) {
      setState(() {
        // Avoid displaying an old match while
        // processing a new photograph.

        _result = null;

        _message = 'Analyzing face...';
      });
    }

    try {
      final CentralRecognitionResult result;
      if (Platform.isIOS) {
        final frame = await _iosFrameCapture.capture(controller);
        if (!_canUpdate || !_isScanning || !_isActive ||
            generation != _scanGeneration) return;
        result = await _recognitionService.recognizeFrame(frame);
      } else {
        image = await controller.takePicture();
        if (!_canUpdate || !_isScanning || !_isActive ||
            generation != _scanGeneration) return;
        result = await _recognitionService.recognizeEmployee(image.path);
      }

      if (!_canUpdate ||
          !_isScanning ||
          !_isActive ||
          generation != _scanGeneration ||
          _cameraController != controller) {
        return;
      }

      setState(() {
        _result = result;

        _message = result.message;
        if (result.recognized) {
          _recognitionTimer?.cancel();
          _isScanning = false;
        }
      });

    } catch (error, stack) {
      if (Platform.isIOS) {
        debugPrint('[IOS RECOGNITION] Failed: ${error.runtimeType}\n$stack');
      }
      if (!_canUpdate ||
          !_isScanning ||
          !_isActive ||
          generation != _scanGeneration) {
        return;
      }

      setState(() {
        _result = null;

        _message = Platform.isIOS
            ? _recognitionErrorMessage(error)
            : 'Recognition failed. Press START to retry.';
        _recognitionTimer?.cancel();
        _isScanning = false;
      });

      debugPrint('Central recognition request failed');

    } finally {

      // Delete temporary captured photograph.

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

  // ==========================================
  // STOP RECOGNITION
  // ==========================================

  String _recognitionErrorMessage(Object error) {
    if (error is ApiException) return error.message;
    if (error is StateError) return error.message.toString();
    if (error is CameraException) {
      return 'Camera error: ${error.code}. Press START to retry.';
    }
    return 'Recognition processing failed (${error.runtimeType}). Press START to retry.';
  }

  void _stopRecognition() {
    _recognitionTimer?.cancel();

    _scanGeneration++;

    if (!_canUpdate) return;

    setState(() {
      _isScanning = false;

      _result = null;

      _message = 'Recognition stopped';
    });
  }

  // ==========================================
  // RELEASE CAMERA
  // ==========================================

  Future<void> _releaseCamera() async {
    _recognitionTimer?.cancel();

    _scanGeneration++;

    _isScanning = false;

    final controller = _cameraController;

    _cameraController = null;

    if (_canUpdate) {
      setState(() {
        _result = null;
      });
    }

    try {
      await _recognitionTask;

    } finally {
      if (controller != null) {
        await controller.dispose();
      }
    }
  }

  // ==========================================
  // APP LIFECYCLE
  // ==========================================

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

      _stopRecognition();

      _scheduleCameraUpdate();
    }
  }

  // ==========================================
  // DISPOSE
  // ==========================================

  @override
  void dispose() {
    _isDisposed = true;

    _isActive = false;

    _isScanning = false;

    _scanGeneration++;

    _recognitionTimer?.cancel();

    WidgetsBinding.instance.removeObserver(this);

    _cameraOperation = _cameraOperation.then(
          (_) async {
        try {
          await _releaseCamera();

        } finally {
          await _recognitionService.dispose();
        }
      },
    ).catchError((Object error) {
      debugPrint(
        'Recognition cleanup failed: $error',
      );
    });

    super.dispose();
  }

  // ==========================================
  // MAIN USER INTERFACE
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Face Recognition'),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.stretch,

            children: [

              const Text(
                'FALCON BIOMETRICS',

                textAlign: TextAlign.center,

                style: TextStyle(
                  fontSize: 24,

                  fontWeight: FontWeight.bold,

                  color: Color(0xFF0F172A),
                ),
              ),

              const SizedBox(height: 5),

              const Text(
                'Employee Identification',

                textAlign: TextAlign.center,

                style: TextStyle(
                  color: Colors.grey,
                ),
              ),

              const SizedBox(height: 20),

              _buildStatistics(),

              const SizedBox(height: 16),

              SizedBox(
                height: 340,

                child: _buildCameraPreview(),
              ),

              const SizedBox(height: 16),

              _buildStatus(),

              const SizedBox(height: 16),

              if (_result != null)
                _buildRecognitionResult(),

              const SizedBox(height: 16),

              ElevatedButton.icon(
                onPressed: _isLoading ||
                    !_isActive ||
                    _errorMessage != null ||
                    _cameraController == null ||
                    (!_isScanning && _isProcessing)
                    ? null
                    : _isScanning
                    ? _stopRecognition
                    : _startRecognition,

                icon: Icon(
                  _isScanning
                      ? Icons.stop_circle
                      : Icons.face,
                ),

                label: Text(
                  _isScanning
                      ? 'STOP RECOGNITION'
                      : 'START RECOGNITION',
                ),

                style: ElevatedButton.styleFrom(
                  backgroundColor:
                  const Color(0xFF0F172A),

                  foregroundColor: Colors.white,

                  minimumSize: const Size(
                    double.infinity,
                    55,
                  ),
                ),
              ),

              const SizedBox(height: 20),

              const Text(
                'Development testing only.\n'
                    'Liveness is not verified.\n'
                    'Attendance is not recorded.',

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
    return const Card(
      child: ListTile(
        leading: Icon(Icons.storage),
        title: Text('Central biometric recognition'),
        subtitle: Text('Matches HR-approved employees on the server'),
      ),
    );
  }

  // ==========================================
  // CAMERA PREVIEW
  // ==========================================

  Widget _buildCameraPreview() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            children: [

              const Icon(
                Icons.error_outline,

                color: Colors.red,

                size: 50,
              ),

              const SizedBox(height: 10),

              Text(
                _errorMessage!,

                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 10),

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
                    isFaceDetected:
                    _result?.recognized == true,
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

                child: Text(
                  _isScanning
                      ? 'LIVE SCANNING'
                      : 'CAMERA READY',

                  style: const TextStyle(
                    color: Colors.white,

                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),

            if (_isProcessing)
              const Positioned(
                bottom: 16,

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

  // ==========================================
  // STATUS MESSAGE
  // ==========================================

  Widget _buildStatus() {
    final recognized =
        _result?.recognized == true;

    final color = recognized
        ? Colors.green
        : Colors.blueGrey;

    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: color.withAlpha(20),

        borderRadius: BorderRadius.circular(12),

        border: Border.all(
          color: color.withAlpha(80),
        ),
      ),

      child: Row(
        children: [

          Icon(
            recognized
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
                fontWeight: FontWeight.bold,

                fontSize: 16,

                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // RECOGNITION RESULT
  // ==========================================

  Widget _buildRecognitionResult() {
    final result = _result!;
    final color = result.recognized ? Colors.green : Colors.orange;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(result.recognized ? Icons.check_circle : Icons.person_search,
                color: color, size: 55),
            const SizedBox(height: 10),
            Text(result.recognized ? (result.fullName ?? '') : result.message,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color)),
            if (result.recognized) ...[
              Text(result.employeeCode ?? ''),
              const Divider(),
              _detail('Company', result.companyName ?? 'Not available'),
              _detail('Department', result.departmentName ?? 'Not available'),
              _detail('Matched Pose', result.matchedPose ?? 'Not available'),
              _detail('Similarity', result.similarityDisplay),
              _detail('Similarity Margin', result.similarityMargin?.toStringAsFixed(4) ?? 'Not available'),
            ],
            _detail('Server Processing', '${result.processingTimeMs} ms'),
            const Divider(),
            _detail('Liveness', 'Not verified'),
            _detail('Attendance', 'Not recorded'),
          ],
        ),
      ),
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
        vertical: 6,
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
              ),
            ),
          ),
        ],
      ),
    );
  }
}
