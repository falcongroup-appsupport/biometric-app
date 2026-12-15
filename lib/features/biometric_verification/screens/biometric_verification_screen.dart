import 'dart:async';

import 'package:camera/camera.dart';
import 'package:falcon_biometrics/features/attendance/models/attendance_request.dart';
import 'package:falcon_biometrics/features/attendance/models/attendance_response.dart';
import 'package:falcon_biometrics/features/attendance/services/attendance_submission_service.dart';
import 'package:falcon_biometrics/features/location/services/location_service.dart';
import 'package:flutter/material.dart';

import '../../camera/services/camera_service.dart';
import '../../location/models/location_validation_result.dart';
import '../../location/services/location_permission_service.dart';
import '../../../core/network/api_exception.dart';
import '../../attendance/services/attendance_service.dart';
import '../../attendance/screens/attendance_success_screen.dart';

import '../../liveness/models/liveness_result.dart';

import '../enums/verification_stage.dart';
import '../models/biometric_verification_result.dart';

import '../services/active_challenge_adapter.dart';
import '../services/verification_session_service.dart';

class BiometricVerificationScreen extends StatefulWidget {
  const BiometricVerificationScreen({
    super.key,
  });

  @override
  State<BiometricVerificationScreen> createState() =>
      _BiometricVerificationScreenState();
}

class _BiometricVerificationScreenState
    extends State<BiometricVerificationScreen>
    with WidgetsBindingObserver {

  final CameraService _cameraService =
  CameraService();

  final VerificationSessionService _sessionService =
  VerificationSessionService();

  final ActiveChallengeAdapter _activeChallenge =
  ActiveChallengeAdapter();
  final AttendanceSubmissionService _attendanceSubmissionService =
  AttendanceSubmissionService();

  final LocationService _locationService =
  LocationService();

  AttendanceResponse? _attendanceResponse;

  AttendanceRequest? _pendingAttendanceRequest;

  bool _isCapturingLocation = false;

  bool _isSubmittingAttendance = false;
  CameraController? _cameraController;


  LivenessResult? _livenessResult;

  VerificationStage _stage =
      VerificationStage.idle;

  Future<void> _operation = Future.value();

  bool _isLoading = true;
  bool _isRunning = false;
  bool _isActive = true;
  bool _isDisposed = false;
  bool _cancelRequested = false;

  String? _errorMessage;

  bool get _canUpdate =>
      mounted && !_isDisposed;

  bool get _canPunch => _isActive && !_isLoading && !_isRunning &&
      !_isCapturingLocation && !_isSubmittingAttendance &&
      _pendingAttendanceRequest == null &&
      _cameraController?.value.isInitialized == true;

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    unawaited(
      _enqueue(_initialize),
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
          _isRunning = false;
          _errorMessage = error is ApiException ? error.message : error is StateError ? error.message.toString() : 'Unable to complete verification. Please try again.';
        });
      },
    );

    return _operation;
  }

  // ==========================================
  // INITIALIZE CAMERA AND MODELS
  // ==========================================

  Future<void> _initialize() async {
    if (!_canUpdate ||
        !_isActive ||
        _cameraController != null || _attendanceResponse != null) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    CameraController? controller;

    try {
      await _sessionService.initialize();

      if (!_canUpdate || !_isActive) return;

      controller =
      await _cameraService.initializeCamera();

      if (!_canUpdate || !_isActive) {
        await controller.dispose();
        return;
      }

      await _sessionService.prepareAttendance(controller);
      if (!_canUpdate || !_isActive) {
        await _sessionService.releaseAttendance();
        await controller.dispose();
        return;
      }
      setState(() {
        _cameraController = controller;
        _isLoading = false;
        _stage = VerificationStage.idle;
      });

    } catch (error) {
      if (controller != null &&
          controller != _cameraController) {
        await controller.dispose();
      }

      if (!_canUpdate) return;

      setState(() {
        _isLoading = false;
        _errorMessage = error is ApiException ? error.message : error is StateError ? error.message.toString() : 'Unable to complete verification. Please try again.';
      });
    }
  }

  // ==========================================
  // START COMBINED VERIFICATION
  // ==========================================

  Future<void> _startVerification(
      String attendanceType,
      ) async {
    final controller = _cameraController;

    if (!_canUpdate ||
        !_isActive ||
        _isLoading ||
        _isRunning ||
        _isSubmittingAttendance ||
        _isCapturingLocation ||
        controller == null ||
        !controller.value.isInitialized) {
      return;
    }
    if (_pendingAttendanceRequest != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Resolve the previous attendance submission first.',
          ),
        ),
      );

      return;
    }
    setState(() {
      _isRunning = true;
      _cancelRequested = false;

      _attendanceResponse = null;
      _livenessResult = null;
      _errorMessage = null;
      _stage = VerificationStage.detectingFace;
    });

    await _enqueue(() async {
      Future<LocationValidationResult>? locationTask;
      final clock = Stopwatch()..start();
      try {
        if (!_canUpdate ||
            !_isActive ||
            _cancelRequested) {
          return;
        }


        // Do not open a permission dialog during camera verification.
        final access = await LocationPermissionService().checkAccess(requestIfDenied: false);
        if (!_canUpdate || !_isActive || _cancelRequested) return;
        if (access == LocationAccessStatus.granted) {
          locationTask = _locationService.captureLocation();
        }
        final result =
        await _sessionService.startVerification(

          attendanceMode: true,

          controller: controller,
          performActiveLiveness: (
              camera,
              referenceEmbedding,
              ) async {

            if (_cancelRequested ||
                !_isActive ||
                _isDisposed) {
              return false;
            }

            return await _activeChallenge.run(

              controller: camera,

              referenceEmbedding: referenceEmbedding,

              onResult: (result) {

                if (!_canUpdate ||
                    !_isActive ||
                    _cancelRequested) {
                  return;
                }

                setState(() {
                  _livenessResult = result;
                });
              },
            );
          },

          onStageChanged: _handleStageChanged,
        );

        if (!_canUpdate ||
            !_isActive ||
            _cancelRequested) {
          return;
        }

        setState(() {

          _stage = result.stage;
        });
        if (result.isVerified) {
          debugPrint("Face verification: ${clock.elapsedMilliseconds} ms");
          await _recordAttendance(result, attendanceType, locationTask: locationTask);
        } else {
          setState(() => _errorMessage = result.message);
        }

      } catch (error) {
        if (!_canUpdate ||
            !_isActive ||
            _cancelRequested) {
          return;
        }

        setState(() {
          _stage = VerificationStage.failed;
          _errorMessage = error is ApiException ? error.message : error is StateError ? error.message.toString() : 'Unable to complete verification. Please try again.';
        });

      } finally {
        // Drain the per-punch location task before allowing another punch.
        await locationTask;
        debugPrint("Attendance operation: ${clock.elapsedMilliseconds} ms");
        if (_canUpdate) {
          setState(() {
            _isRunning = false;
          });
        }
      }
    });
  }

  // ==========================================
  // HANDLE VERIFICATION STAGES
  // ==========================================
// ==========================================
// CAPTURE GPS AND RECORD ATTENDANCE
// ==========================================

  Future<void> _recordAttendance(
      BiometricVerificationResult verification,
      String attendanceType, {
      Future<LocationValidationResult>? locationTask,
      }) async {

    if (!_canUpdate ||
        !_isActive ||
        _cancelRequested) {
      return;
    }
    if (!verification.isReadyForAttendance) {

      throw ApiException(
        'Live face verification failed. '
            'Please try again.',
      );
    }

    if (_isCapturingLocation ||
        _isSubmittingAttendance ||
        _pendingAttendanceRequest != null) {
      return;
    }

    try {

      // STEP 1: CAPTURE GPS

      setState(() {
        _isCapturingLocation = true;
        _errorMessage = null;
      });

      final gpsClock = Stopwatch()..start();
      final locationResult =
      await (locationTask ?? _locationService.captureLocation());
      debugPrint("GPS remaining wait: ${gpsClock.elapsedMilliseconds} ms");

      if (!_canUpdate ||
          !_isActive ||
          _cancelRequested) {
        return;
      }

// Validate GPS result

      if (!locationResult.isValid) {
        throw StateError(
          locationResult.message,
        );
      }

// Extract actual GPS location

      final location = locationResult.location;

      if (location == null) {
        throw StateError(
          'GPS location unavailable',
        );
      }

      // STEP 2: PREPARE ATTENDANCE REQUEST

      final request =
      _attendanceSubmissionService.prepareRequest(

        verification: verification,

        attendanceType: attendanceType,

        location: location.toJson(),
      );

      // STEP 3: RETAIN REQUEST UNTIL CONFIRMED

      setState(() {
        _pendingAttendanceRequest = request;
        _isCapturingLocation = false;
        _isSubmittingAttendance = true;
      });

      // STEP 4: SEND TO SPRING BOOT

      final apiClock = Stopwatch()..start();
      final response =
      await _attendanceSubmissionService.submit(
        request,
      );
      debugPrint("Attendance API: ${apiClock.elapsedMilliseconds} ms");

      _pendingAttendanceRequest = null;

      if (!_canUpdate) return;

      // STEP 5: STORE SERVER RESPONSE

      setState(() {
        _attendanceResponse = response;

        _errorMessage = null;
      });

      if (!_isActive || _cancelRequested) return;

      await _releaseCamera();
    } on AttendanceSubmissionUncertainException catch (error) {
      if (_canUpdate) setState(() => _errorMessage = error.message);
    } on ApiException catch (error) {
      _pendingAttendanceRequest = null;
      if (_canUpdate) setState(() {
        _stage = VerificationStage.failed;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (_canUpdate) setState(() {
        _stage = VerificationStage.failed;
        _errorMessage = _pendingAttendanceRequest != null
            ? 'Attendance not confirmed. Retry the same request.'
            : error is StateError ? error.message.toString()
            : 'Unable to record attendance. Please try again.';
      });

    } finally {

      if (_canUpdate) {

        setState(() {
          _isCapturingLocation = false;
          _isSubmittingAttendance = false;
        });
      }
    }
  }
  void _handleStageChanged(
      VerificationStage stage,
      ) {
    if (!_canUpdate ||
        !_isActive ||
        _cancelRequested) {
      return;
    }

    setState(() {
      _stage = stage;
    });
  }

  // ==========================================
  // CANCEL VERIFICATION
  // ==========================================

  void _cancelVerification() {
    if (_isSubmittingAttendance) return;
    _cancelRequested = true;

    _sessionService.cancel();

    _activeChallenge.cancel();

    if (!_canUpdate) return;

    setState(() {

      _livenessResult = null;
      _stage = VerificationStage.cancelled;
    });
  }

  // ==========================================
  // RELEASE CAMERA
  // ==========================================

  Future<void> _releaseCamera() async {
    final controller = _cameraController;

    _cameraController = null;

    if (_canUpdate) {
      setState(() {
        _isLoading = false;
        _isRunning = false;
      });
    }

    if (controller != null) {
      try { await _sessionService.releaseAttendance(); } finally { await controller.dispose(); }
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

      unawaited(
        _enqueue(_initialize),
      );

    } else {
      _isActive = false;

      _cancelVerification();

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
    _cancelRequested = true;

    WidgetsBinding.instance.removeObserver(this);

    _sessionService.cancel();
    _activeChallenge.cancel();

    unawaited(
      _enqueue(() async {
        try {
          await _releaseCamera();
        } finally {
          try {
            await _activeChallenge.dispose();
          } finally {
            await _sessionService.dispose();
          }
        }
      }),
    );

    super.dispose();
  }

  // ==========================================
  // MAIN UI
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final response = _attendanceResponse;
    if (response != null && !_isRunning && !_isSubmittingAttendance) {
      return AttendanceSuccessScreen(
        attendance: response,
        onDone: () {
          if (!_canUpdate) return;
          setState(() {
            _attendanceResponse = null;
            _errorMessage = null;
            _stage = VerificationStage.idle;
          });
          unawaited(_enqueue(_initialize));
        },
      );
    }
    return PopScope(
      canPop: !_isRunning &&
          !_isLoading &&
          !_isCapturingLocation &&
          !_isSubmittingAttendance &&
          _pendingAttendanceRequest == null,

      child: Scaffold(
        backgroundColor: Colors.black,

        body: SafeArea(
          child: Column(
            children: [

              Expanded(
                child: _buildCameraPreview(),
              ),

              if (_isRunning ||
                  _isCapturingLocation ||
                  _isSubmittingAttendance)

                Container(
                  width: double.infinity,
                  color: Colors.black,
                  padding: const EdgeInsets.all(16),

                  child: Text(
                    _isCapturingLocation
                        ? 'Getting location...'
                        : _isSubmittingAttendance
                        ? 'Recording attendance...'
                        : _stage ==
                        VerificationStage.activeLiveness
                        ? _livenessResult?.message ??
                        'Look at the camera'
                        : 'Verifying face...',

                    textAlign: TextAlign.center,

                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                    ),
                  ),
                ),

              if (_errorMessage != null)

                Container(
                  width: double.infinity,

                  padding: const EdgeInsets.all(16),

                  color: const Color(0xFF991B1B),

                  child: Text(
                    _errorMessage!,

                    textAlign: TextAlign.center,

                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                    ),
                  ),
                ),

              Padding(
                padding: const EdgeInsets.all(16),

                child: _buildAttendanceControls(),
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
    final controller = _cameraController;

    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: Colors.white,
        ),
      );
    }

    if (controller == null ||
        !controller.value.isInitialized) {

      return Center(
        child: ElevatedButton(
          onPressed: !_isActive || _isRunning
              ? null
              : () {
            unawaited(_enqueue(_initialize));
          },

          child: const Text('RETRY CAMERA'),
        ),
      );
    }

    return SizedBox.expand(
      child: Center(
        child: CameraPreview(controller),
      ),
    );
  }
  Future<void> _retryAttendance() async {
    final request = _pendingAttendanceRequest;
    if (request == null || !_canUpdate || !_isActive ||
        _isRunning || _isSubmittingAttendance) return;

    setState(() {
      _isSubmittingAttendance = true;
      _errorMessage = null;
    });

    await _enqueue(() async {
      try {
        if (!_canUpdate || !_isActive) return;
        final response = await _attendanceSubmissionService.submit(request);
        _pendingAttendanceRequest = null;
        if (!_canUpdate) return;
        setState(() {
          _attendanceResponse = response;

          _stage = VerificationStage.verified;
          _errorMessage = null;
        });
        await _releaseCamera();
      } on AttendanceSubmissionUncertainException catch (error) {
        if (_canUpdate) setState(() => _errorMessage = error.message);
      } on ApiException catch (error) {
        // A rejection of a retry does not necessarily resolve the original attempt.
        if (_canUpdate) setState(() => _errorMessage =
            '${error.message} Contact HR to confirm the previous attempt.');
      } catch (_) {
        if (_canUpdate) setState(() => _errorMessage =
            'Attendance not confirmed. Contact HR or retry the same request.');
      } finally {
        if (_canUpdate) {
          setState(() => _isSubmittingAttendance = false);
        }
      }
    });
  }

  Future<void> _resolvePendingAttendance() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Resolve pending attendance'),
        content: const Text('Continue only after HR has checked whether the previous request was saved. This clears the local retry request; it does not cancel a server record.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('HR confirmed')),
        ],
      ),
    );
    if (confirmed != true || !_canUpdate || _isSubmittingAttendance) return;
    setState(() {
      _pendingAttendanceRequest = null;
      _errorMessage = null;

      _stage = VerificationStage.idle;
    });
  }

  Widget _buildAttendanceControls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: ElevatedButton.icon(
              onPressed: _canPunch ? () => _startVerification('CHECK_IN') : null,
              icon: const Icon(Icons.login),
              label: const Text('CHECK IN'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF15803D),
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 55),
              ),
            )),
            const SizedBox(width: 12),
            Expanded(child: ElevatedButton.icon(
              onPressed: _canPunch ? () => _startVerification('CHECK_OUT') : null,
              icon: const Icon(Icons.logout),
              label: const Text('CHECK OUT'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1D4ED8),
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 55),
              ),
            )),
          ],
        ),
        if (_pendingAttendanceRequest != null && !_isSubmittingAttendance && !_isRunning) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _isActive ? _retryAttendance : null,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry Attendance Submission'),
          ),
          const Text('If retry keeps failing, contact HR to confirm whether the record was saved.'),
          TextButton(
            onPressed: _isActive ? _resolvePendingAttendance : null,
            child: const Text('Resolve with HR'),
          ),
        ],
      ],
    );
  }

}
