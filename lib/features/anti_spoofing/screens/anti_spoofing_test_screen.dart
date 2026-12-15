import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../models/anti_spoofing_result.dart';
import '../services/anti_spoofing_service.dart';

class AntiSpoofingTestScreen extends StatefulWidget {
  const AntiSpoofingTestScreen({super.key});

  @override
  State<AntiSpoofingTestScreen> createState() =>
      _AntiSpoofingTestScreenState();
}

class _AntiSpoofingTestScreenState
    extends State<AntiSpoofingTestScreen>
    with WidgetsBindingObserver {

  CameraController? _cameraController;

  final AntiSpoofingService _antiSpoofingService =
  AntiSpoofingService();

  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.fast,
      minFaceSize: 0.15,
    ),
  );

  AntiSpoofingResult? _result;

  bool _isInitializing = true;
  bool _isProcessing = false;
  bool _modelReady = false;
  bool _disposed = false;
  bool _foreground = true;

  String? _errorMessage;

  Future<void> _queue = Future<void>.value();

  Future<void> _runSerial(
      Future<void> Function() operation,
      ) {
    final next = _queue.then((_) => operation());

    _queue = next.then<void>(
          (_) {},
      onError: (Object error, StackTrace stack) {
        debugPrint('Anti-spoofing operation failed: $error');
      },
    );

    return next;
  }

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _runSerial(_initialize);
  }

  Future<void> _initialize() async {
    if (_disposed || !_foreground) return;

    if (mounted) {
      setState(() {
        _isInitializing = true;
        _errorMessage = null;
      });
    }

    CameraController? newController;

    try {
      if (!_modelReady) {
        await _antiSpoofingService.initialize();
        _modelReady = true;
      }

      if (_disposed || !_foreground) return;

      final cameras = await availableCameras();

      final frontCameras = cameras.where(
            (camera) =>
        camera.lensDirection ==
            CameraLensDirection.front,
      );

      if (frontCameras.isEmpty) {
        throw Exception('Front camera not available');
      }

      newController = CameraController(
        frontCameras.first,
        ResolutionPreset.medium,
        enableAudio: false,
      );

      await newController.initialize();

      if (_disposed || !_foreground) {
        await newController.dispose();
        return;
      }

      _cameraController = newController;

      if (mounted) {
        setState(() {
          _isInitializing = false;
        });
      }

    } catch (error) {
      if (newController != null &&
          newController != _cameraController) {
        await newController.dispose();
      }

      if (mounted && !_disposed) {
        setState(() {
          _isInitializing = false;
          _errorMessage = error.toString();
        });
      }
    }
  }

  Future<void> _testLiveness() async {
    if (_isProcessing ||
        _isInitializing ||
        _disposed ||
        !_foreground) {
      return;
    }

    setState(() {
      _isProcessing = true;
      _result = null;
      _errorMessage = null;
    });

    await _runSerial(() async {
      XFile? capturedImage;

      try {
        final controller = _cameraController;

        if (_disposed ||
            !_foreground ||
            controller == null ||
            !controller.value.isInitialized) {
          return;
        }

        capturedImage = await controller.takePicture();

        final inputImage = InputImage.fromFilePath(
          capturedImage.path,
        );

        final faces = await _faceDetector.processImage(
          inputImage,
        );

        if (faces.isEmpty) {
          throw Exception('No face detected');
        }

        if (faces.length != 1) {
          throw Exception(
            'Only one face must be visible',
          );
        }

        final face = faces.first;

        if (face.boundingBox.width < 70 ||
            face.boundingBox.height < 70) {
          throw Exception(
            'Move closer to the camera',
          );
        }

        final result =
        await _antiSpoofingService.checkLiveness(
          imagePath: capturedImage.path,
          boundingBox: face.boundingBox,
        );

        debugPrint('ANTI-SPOOFING RESULT');
        debugPrint('Live: ${result.isLive}');
        debugPrint('Live score: ${result.liveScore}');
        debugPrint('Spoof score: ${result.spoofScore}');
        debugPrint('Class: ${result.predictedClass}');
        debugPrint('Scores: ${result.scores}');
        debugPrint(
          'Processing: ${result.processingTimeMs} ms',
        );

        if (mounted && !_disposed && _foreground) {
          setState(() {
            _result = result;
          });
        }

      } catch (error) {
        if (mounted && !_disposed) {
          setState(() {
            _errorMessage = error.toString();
          });
        }

      } finally {
        if (capturedImage != null) {
          try {
            final file = File(capturedImage.path);

            if (await file.exists()) {
              await file.delete();
            }
          } catch (error) {
            debugPrint(
              'Temporary image cleanup failed',
            );
          }
        }

        if (mounted && !_disposed) {
          setState(() {
            _isProcessing = false;
          });
        }
      }
    });
  }

  Future<void> _releaseCamera() async {
    final controller = _cameraController;

    _cameraController = null;

    if (controller != null) {
      await controller.dispose();
    }
  }

  @override
  void didChangeAppLifecycleState(
      AppLifecycleState state,
      ) {
    if (_disposed) return;

    if (state == AppLifecycleState.resumed) {
      _foreground = true;

      _runSerial(() async {
        if (_disposed || !_foreground) return;

        if (_cameraController == null) {
          await _initialize();
        }
      });

    } else {
      _foreground = false;

      if (mounted) {
        setState(() {
          _isInitializing = true;
          _result = null;
        });
      }

      _runSerial(_releaseCamera);
    }
  }

  @override
  void dispose() {
    _disposed = true;

    WidgetsBinding.instance.removeObserver(this);

    _runSerial(() async {
      try {
        await _releaseCamera();
      } finally {
        try {
          await _faceDetector.close();
        } finally {
          _antiSpoofingService.dispose();
        }
      }
    });

    super.dispose();
  }
  Widget _buildCameraPreview() {
    final controller = _cameraController;

    if (_isInitializing) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (controller == null ||
        !controller.value.isInitialized) {
      return const Center(
        child: Text('Camera unavailable'),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: CameraPreview(controller),
          ),

          IgnorePointer(
            child: Center(
              child: Container(
                width: 200,
                height: 270,
                decoration: BoxDecoration(
                  borderRadius:
                  BorderRadius.circular(150),
                  border: Border.all(
                    color: _result == null
                        ? Colors.white
                        : _result!.isLive
                        ? Colors.greenAccent
                        : Colors.redAccent,
                    width: 3,
                  ),
                ),
              ),
            ),
          ),

          const Positioned(
            bottom: 16,
            left: 8,
            right: 8,
            child: Text(
              'Position face inside the guide',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                shadows: [
                  Shadow(
                    color: Colors.black,
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResult() {
    final result = _result;

    if (result == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Center(
            child: Text(
              'Capture a face to test liveness',
            ),
          ),
        ),
      );
    }

    final color = result.isLive
        ? Colors.green
        : Colors.red;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(
              result.isLive
                  ? Icons.verified_user
                  : Icons.gpp_bad,
              color: color,
              size: 48,
            ),

            const SizedBox(height: 8),

            Text(
              result.isLive
                  ? 'LIVE FACE DETECTED'
                  : 'POSSIBLE SPOOF DETECTED',
              style: TextStyle(
                color: color,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            const Divider(),

            _buildValue(
              'Live score',
              '${(result.liveScore * 100).toStringAsFixed(2)}%',
            ),

            _buildValue(
              'Spoof score',
              '${(result.spoofScore * 100).toStringAsFixed(2)}%',
            ),

            _buildValue(
              'Predicted class',
              result.predictedClass.toString(),
            ),

            _buildValue(
              'Processing time',
              '${result.processingTimeMs} ms',
            ),

            _buildValue(
              'Model',
              'MiniFASNet V2',
            ),

            const Divider(),

            Text(
              'Raw scores: ${result.scores.map(
                    (score) => score.toStringAsFixed(4),
              ).join(', ')}',
            ),

            const SizedBox(height: 8),

            Text(result.message),
          ],
        ),
      ),
    );
  }

  Widget _buildValue(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 6,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(label),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Anti-Spoofing Test'),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              SizedBox(
                height: 360,
                width: double.infinity,
                child: _buildCameraPreview(),
              ),

              const SizedBox(height: 16),

              if (_errorMessage != null)
                Card(
                  color: Colors.red.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(
                        color: Colors.red,
                      ),
                    ),
                  ),
                ),

              _buildResult(),

              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _isInitializing ||
                      _isProcessing ||
                      _cameraController == null
                      ? null
                      : _testLiveness,

                  icon: _isProcessing
                      ? const SizedBox(
                    width: 20,
                    height: 20,
                    child:
                    CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                      : const Icon(
                    Icons.document_scanner,
                  ),

                  label: Text(
                    _isProcessing
                        ? 'ANALYZING FACE...'
                        : 'TEST LIVENESS',
                  ),
                ),
              ),

              if (!_isInitializing &&
                  _cameraController == null)
                TextButton(
                  onPressed: () {
                    _runSerial(_initialize);
                  },
                  child: const Text('Retry camera'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}