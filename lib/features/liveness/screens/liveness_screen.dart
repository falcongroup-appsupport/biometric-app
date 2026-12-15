
import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../camera/services/camera_service.dart';
import '../../camera/widgets/face_guide_painter.dart';

import '../config/liveness_config.dart';
import '../models/liveness_challenge.dart';
import '../models/liveness_result.dart';
import '../services/liveness_camera_service.dart';
import '../widgets/liveness_progress.dart';

class LivenessScreen extends StatefulWidget {
  const LivenessScreen({super.key});

  @override
  State<LivenessScreen> createState() =>
      _LivenessScreenState();
}

class _LivenessScreenState
    extends State<LivenessScreen>
    with WidgetsBindingObserver {

  final CameraService _cameraService =
  CameraService();

  final LivenessCameraService _livenessService =
  LivenessCameraService();

  CameraController? _cameraController;

  StreamSubscription<LivenessResult>?
  _resultSubscription;

  StreamSubscription<String>?
  _errorSubscription;

  Timer? _countdownTimer;

  final Stopwatch _sessionClock = Stopwatch();

  Future<void> _operation = Future.value();

  LivenessResult? _result;

  bool _isLoading = true;

  bool _isRunning = false;

  bool _isBusy = false;

  bool _isActive = true;

  bool _isDisposed = false;

  int _remainingSeconds =
      LivenessConfig.sessionTimeout.inSeconds;

  String? _errorMessage;

  String _message =
      'Initializing camera...';

  bool get _canUpdate =>
      mounted && !_isDisposed;

  bool get _isCompleted =>
      _result?.isCompleted == true;

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _resultSubscription =
        _livenessService.results.listen(
          _handleResult,
        );

    _errorSubscription =
        _livenessService.errors.listen(
          _handleError,
        );

    unawaited(
      _enqueue(_initializeCamera),
    );
  }

  // ==========================================
  // SERIALIZE OPERATIONS
  // ==========================================

  Future<void> _enqueue(
      Future<void> Function() action,
      ) {
    final next = _operation.then(
          (_) => action(),
    );

    _operation = next.then<void>(
          (_) {},

      onError: (Object error, StackTrace stack) {
        if (!_canUpdate) return;

        setState(() {
          _isLoading = false;
          _isBusy = false;
          _isRunning = false;
          _errorMessage = error.toString();
        });
      },
    );

    return _operation;
  }

  // ==========================================
  // INITIALIZE CAMERA
  // ==========================================

  Future<void> _initializeCamera() async {
    if (!_canUpdate ||
        !_isActive ||
        _cameraController != null) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _message = 'Initializing camera...';
    });

    CameraController? controller;

    try {
      controller =
      await _cameraService.initializeCamera();

      if (!_canUpdate || !_isActive) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
        _isLoading = false;
        _message = 'Ready for liveness verification';
      });

    } catch (error) {
      if (!_canUpdate) return;

      setState(() {
        _isLoading = false;
        _errorMessage = error.toString();
      });
    }
  }

  // ==========================================
  // START VERIFICATION
  // ==========================================

  Future<void> _startVerification() async {
    if (!_canUpdate ||
        !_isActive ||
        _isBusy ||
        _isRunning) {
      return;
    }

    final controller = _cameraController;

    if (controller == null ||
        !controller.value.isInitialized) {
      return;
    }

    setState(() {
      _isBusy = true;
      _isRunning = true;
      _result = null;
      _errorMessage = null;

      _remainingSeconds =
          LivenessConfig.sessionTimeout.inSeconds;

      _message = 'Look straight at the camera';
    });

    await _enqueue(() async {
      try {
        if (!_canUpdate || !_isActive) {
          return;
        }

        await _livenessService.startSession(
          controller,
        );

        if (!_canUpdate ||
            !_isActive ||
            !_isRunning) {

          await _livenessService.stopSession();
          return;
        }

        _startCountdown();

      } catch (error) {
        _handleError(error.toString());

      } finally {
        if (_canUpdate) {
          setState(() {
            _isBusy = false;
          });
        }
      }
    });
  }

  // ==========================================
  // HANDLE LIVENESS RESULT
  // ==========================================

  void _handleResult(LivenessResult result) {
    if (!_canUpdate ||
        !_isActive ||
        !_isRunning) {
      return;
    }

    final finished =
        result.isCompleted ||
            result.isFailed ||
            result.isExpired;

    if (finished) {
      _stopCountdown();
    }

    setState(() {
      _result = result;
      _message = result.message;

      if (finished) {
        _isRunning = false;
      }
    });
  }

  // ==========================================
  // HANDLE ERRORS
  // ==========================================

  void _handleError(String message) {
    if (!_canUpdate || !_isActive) return;

    _stopCountdown();

    setState(() {
      _isRunning = false;
      _result = null;
      _errorMessage = message;
      _message = 'Verification failed';
    });
  }

  // ==========================================
  // COUNTDOWN TIMER
  // ==========================================

  void _startCountdown() {
    _countdownTimer?.cancel();

    _sessionClock
      ..reset()
      ..start();

    _countdownTimer = Timer.periodic(
      const Duration(milliseconds: 250),

          (_) {
        if (!_canUpdate || !_isRunning) {
          _stopCountdown();
          return;
        }

        final remaining =
            LivenessConfig.sessionTimeout -
                _sessionClock.elapsed;

        final seconds =
        (remaining.inMilliseconds / 1000)
            .ceil()
            .clamp(
          0,
          LivenessConfig
              .sessionTimeout.inSeconds,
        )
            .toInt();

        if (seconds != _remainingSeconds) {
          setState(() {
            _remainingSeconds = seconds;
          });
        }
      },
    );
  }

  void _stopCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _sessionClock.stop();
  }

  // ==========================================
  // CANCEL VERIFICATION
  // ==========================================

  Future<void> _cancelVerification() async {
    if (!_canUpdate || _isBusy) return;

    _stopCountdown();

    setState(() {
      _isRunning = false;
      _isBusy = true;
      _result = null;
      _message = 'Verification cancelled';
    });

    await _enqueue(() async {
      try {
        await _livenessService.stopSession();

      } finally {
        if (_canUpdate) {
          setState(() {
            _isBusy = false;
          });
        }
      }
    });
  }

  // ==========================================
  // RELEASE CAMERA
  // ==========================================

  Future<void> _releaseCamera() async {
    _stopCountdown();

    final controller = _cameraController;

    _cameraController = null;

    if (_canUpdate) {
      setState(() {
        _isRunning = false;
        _result = null;
      });
    }

    try {
      await _livenessService.stopSession();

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

      unawaited(
        _enqueue(_initializeCamera),
      );

    } else {
      _isActive = false;

      _stopCountdown();

      if (_canUpdate) {
        setState(() {
          _isRunning = false;
          _result = null;
          _message = 'Verification interrupted';
        });
      }

      unawaited(
        _enqueue(_releaseCamera),
      );
    }
  }

  // ==========================================
  // DISPOSE
  // ==========================================

  @override
  void dispose() {
    _isDisposed = true;
    _isActive = false;
    _isRunning = false;

    WidgetsBinding.instance.removeObserver(this);

    _stopCountdown();

    _resultSubscription?.cancel();
    _errorSubscription?.cancel();

    unawaited(
      _enqueue(() async {
        try {
          await _releaseCamera();

        } finally {
          await _livenessService.dispose();
        }
      }),
    );

    super.dispose();
  }

  // ==========================================
  // MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Liveness Verification',
        ),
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

              const SizedBox(height: 6),

              const Text(
                'Active Liveness Verification',

                textAlign: TextAlign.center,

                style: TextStyle(
                  color: Colors.grey,
                ),
              ),

              const SizedBox(height: 16),

              LivenessProgress(
                result: _result,
                remainingSeconds:
                _remainingSeconds,
              ),

              const SizedBox(height: 16),

              SizedBox(
                height: 340,
                child: _buildCameraPreview(),
              ),

              const SizedBox(height: 16),

              _buildChallengeCard(),

              const SizedBox(height: 16),

              if (_errorMessage != null)
                _buildErrorCard(),

              if (_isCompleted)
                _buildSuccessCard(),

              const SizedBox(height: 16),

              ElevatedButton.icon(
                onPressed: _isLoading ||
                    _isBusy ||
                    !_isActive ||
                    _cameraController == null
                    ? null
                    : _isRunning
                    ? _cancelVerification
                    : _startVerification,

                icon: Icon(
                  _isRunning
                      ? Icons.cancel_outlined
                      : Icons.shield_outlined,
                ),

                label: Text(
                  _isRunning
                      ? 'CANCEL VERIFICATION'
                      : _isCompleted
                      ? 'VERIFY AGAIN'
                      : 'START VERIFICATION',
                ),

                style: ElevatedButton.styleFrom(
                  backgroundColor:
                  const Color(0xFF0F172A),

                  foregroundColor: Colors.white,

                  minimumSize:
                  const Size(double.infinity, 55),
                ),
              ),

              const SizedBox(height: 16),

              const Text(
                'Development testing only.\n'
                    'Active challenges are not proof '
                    'of secure liveness.\n'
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
  // CAMERA PREVIEW
  // ==========================================

  Widget _buildCameraPreview() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    final controller = _cameraController;

    if (controller == null ||
        !controller.value.isInitialized) {

      return Center(
        child: ElevatedButton(
          onPressed: _isActive && !_isBusy
              ? () {
            unawaited(
              _enqueue(_initializeCamera),
            );
          }
              : null,

          child: const Text('RETRY CAMERA'),
        ),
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
                padding:
                const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),

                decoration: BoxDecoration(
                  color: Colors.black54,

                  borderRadius:
                  BorderRadius.circular(20),
                ),

                child: Text(
                  _isCompleted
                      ? 'COMPLETED'
                      : _isRunning
                      ? 'LIVE VERIFICATION'
                      : 'CAMERA READY',

                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // CHALLENGE CARD
  // ==========================================

  Widget _buildChallengeCard() {
    final challenge =
        _result?.currentChallenge;

    IconData icon = Icons.face;

    if (_isCompleted) {
      icon = Icons.check_circle;

    } else if (
    challenge == LivenessChallenge.blink) {

      icon = Icons.visibility;

    } else if (
    challenge == LivenessChallenge.turnLeft) {

      icon = Icons.turn_left;

    } else if (
    challenge == LivenessChallenge.turnRight) {

      icon = Icons.turn_right;
    }

    final color = _isCompleted
        ? Colors.green
        : const Color(0xFF2563EB);

    return Container(
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: color.withAlpha(15),

        borderRadius:
        BorderRadius.circular(16),

        border: Border.all(
          color: color.withAlpha(80),
        ),
      ),

      child: Column(
        children: [
          Icon(
            icon,
            size: 48,
            color: color,
          ),

          const SizedBox(height: 12),

          Text(
            _isCompleted
                ? 'Challenges Completed'
                : _isRunning
                ? challenge?.label ??
                'Look at the camera'
                : 'Liveness Verification',

            textAlign: TextAlign.center,

            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            _message,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ERROR CARD
  // ==========================================

  Widget _buildErrorCard() {
    return Card(
      color: Colors.red.shade50,

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Row(
          children: [
            const Icon(
              Icons.error_outline,
              color: Colors.red,
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Text(
                _errorMessage ?? '',

                style: const TextStyle(
                  color: Colors.red,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // SUCCESS CARD
  // ==========================================

  Widget _buildSuccessCard() {
    return Card(
      color: Colors.green.shade50,

      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          children: [
            const Icon(
              Icons.verified_outlined,
              color: Colors.green,
              size: 60,
            ),

            const SizedBox(height: 12),

            const Text(
              'Active Challenges Passed',

              style: TextStyle(
                fontSize: 22,
                color: Colors.green,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            Text(
              'Completed: '
                  '${_result?.completedChallenges}'
                  ' / '
                  '${_result?.totalChallenges}',
            ),

            const SizedBox(height: 8),

            const Text(
              'Anti-spoofing: Not verified',
            ),

            const Text(
              'Attendance: Not recorded',
            ),
          ],
        ),
      ),
    );
  }
}
