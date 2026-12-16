import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import '../../anti_spoofing/services/anti_spoofing_service.dart';
import '../../anti_spoofing/config/anti_spoofing_config.dart';
import '../config/verification_config.dart';
import '../enums/verification_stage.dart';
import '../models/biometric_verification_result.dart';
import 'normalized_camera_frame.dart';
import '../../../core/config/attendance_image_config.dart';
import '../../attendance/models/attendance_image_result.dart';
import '../../attendance/services/attendance_image_service.dart';
import 'face_continuity_service.dart';

/// Attendance only. No frame is written to disk.
class ContinuousVerificationService {
  final _frames = NormalizedCameraFrameService();

  CameraController? _streamController;
  void Function(CameraImage)? _consumer;
  FaceDetector? _detector;

  Future<void> prepare(CameraController controller) async {
    if (identical(_streamController, controller) && controller.value.isStreamingImages) return;
    if (controller.value.isStreamingImages) throw StateError('Camera already streaming');
    await controller.startImageStream((frame) => _consumer?.call(frame));
    _streamController = controller;
  }

  Future<void> release() async {
    _consumer = null;
    final controller = _streamController;
    _streamController = null;
    if (controller != null && controller.value.isStreamingImages) {
      await controller.stopImageStream();
    }
  }

  Future<void> dispose() async {
    try { await release(); } finally {
      await _detector?.close();
      _detector = null;
    }
  }

  Future<BiometricVerificationResult> verify({
    required CameraController controller,
    required AntiSpoofingService antiSpoofing,
    required FaceContinuityService continuity,
    required bool Function() cancelled,
    required void Function(VerificationStage) onStageChanged,
  }) async {
    final detector = _detector ??= FaceDetector(options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.fast,
      enableTracking: true,
      minFaceSize: 0.05,
    ));
    final clock = Stopwatch()..start();
    final done = Completer<BiometricVerificationResult>();
    final embeddings = <List<double>>[];
    final scores = <double>[];
    double minSimilarity = 1;
    int? trackingId;
    Rect? previousBox;
    int lastSeen = 0;
    int lastSample = -1000;
    int? lastRotation;
    int? lastWidth;
    int? lastHeight;
    Future<void>? processing;
    AttendanceImageResult? attendanceImage;
    String lastReason = 'Please look towards the camera.';
    BiometricVerificationResult result(bool ok, String message, {bool cancel = false}) =>
      BiometricVerificationResult(
        isVerified: ok, attendanceMode: true,
        passiveLivenessPassed: ok, activeLivenessPassed: false,
        finalPassiveLivenessPassed: ok, faceContinuityPassed: ok,
        initialLiveScore: scores.isEmpty ? null : scores.first,
        finalLiveScore: scores.isEmpty ? null : scores.last,
        faceContinuitySimilarity: embeddings.length < 2 ? null : minSimilarity,
        stage: ok ? VerificationStage.verified : cancel ? VerificationStage.cancelled : VerificationStage.failed,
        message: message, processingTimeMs: clock.elapsedMilliseconds,
        completedAt: DateTime.now().toUtc(),
        attendanceImage: ok ? attendanceImage : null,
        verifiedEmbedding: ok ? List<double>.unmodifiable(embeddings.last) : null,
      );
    void finish(bool ok, String message, {bool cancel = false}) {
      if (!done.isCompleted) done.complete(result(ok, message, cancel: cancel));
    }
    void reset() {
      embeddings.clear(); scores.clear(); minSimilarity = 1;
      trackingId = null; previousBox = null;
    }
    bool expired() => done.isCompleted || cancelled() || clock.elapsedMilliseconds >= 12000;
    Future<void> process(CameraImage frame) async {
      try {
        final capturedAt = DateTime.now().toUtc();
        final frameClock = Stopwatch()..start();
        final normalized = _frames.convert(frame, controller);
        debugPrint('Frame conversion: ${frameClock.elapsedMilliseconds} ms');
        final image = normalized.image;
        if (lastRotation != normalized.rotation || lastWidth != image.width || lastHeight != image.height) {
          reset();
          lastRotation = normalized.rotation; lastWidth = image.width; lastHeight = image.height;
          debugPrint('Normalized attendance frame: ${image.width}x${image.height}, rotation=${normalized.rotation}, format=${frame.format.group}');
        }
        final detectClock = Stopwatch()..start();
        final faces = await detector.processImage(
          normalized.input,
        );

        debugPrint(
          '[MLKIT RESULT] '
              'faces=${faces.length}, '
              'width=${image.width}, '
              'height=${image.height}, '
              'rotation=${normalized.rotation}, '
              'processing=${detectClock.elapsedMilliseconds} ms',
        );

        for (final face in faces) {
          debugPrint(
            '[MLKIT FACE] '
                'width=${face.boundingBox.width}, '
                'height=${face.boundingBox.height}',
          );
        }
        if (expired()) return;
        final ranked = faces.toList()..sort((a,b) => _area(b.boundingBox).compareTo(_area(a.boundingBox)));
        if (ranked.isEmpty) { if (clock.elapsedMilliseconds-lastSeen > 2500) reset(); lastReason = 'No face visible.'; return; }
        final face = ranked.first;
        final box = face.boundingBox;
        if (ranked.skip(1).any((f) => box.overlaps(f.boundingBox) || _area(box) < 2.25 * _area(f.boundingBox))) {
          reset(); lastReason = 'Please keep one clear foreground face.'; return;
        }
        if (box.width < VerificationConfig.minimumFaceSize || box.height < VerificationConfig.minimumFaceSize) {
          lastReason = 'Please keep your face visible.'; return;
        }
        final now = clock.elapsedMilliseconds;
        if (previousBox != null && (now-lastSeen > 2500 ||
            (trackingId != null && face.trackingId != null && trackingId != face.trackingId) ||
            (box.center-previousBox!.center).distance > math.max(box.width, previousBox!.width))) {
          reset();
        }
        trackingId = face.trackingId; previousBox = box; lastSeen = now;
        if (box.left < 0 || box.top < 0 || box.right > image.width || box.bottom > image.height) {
          lastReason = 'Please keep your full face visible.'; return;
        }
        final quality = _quality(image, box);
        debugPrint('Attendance frame: faces=${faces.length}, face=${box.width}x${box.height}, faceRatio=${(box.width/image.width).toStringAsFixed(3)}, sharpness=${quality.$1.toStringAsFixed(1)}, brightness=${quality.$2.toStringAsFixed(1)}');
        if (quality.$1 < 35 || quality.$2 < 35 || quality.$2 > 225) {
          lastReason = 'Please look towards the camera in suitable lighting.'; return;
        }
        onStageChanged(VerificationStage.passiveLiveness);
        final live = await antiSpoofing.checkLiveness(image: image, boundingBox: box);
        if (expired()) return;
        // A spoof-class prediction is a hard rejection. A live-class
        // prediction below the acceptance threshold is inconclusive.
        if (!live.liveScore.isFinite ||
            live.predictedClass != AntiSpoofingConfig.liveClassIndex) {
          finish(false, 'Face authenticity could not be verified.');
          return;
        }
        if (!live.isLive ||
            live.liveScore < VerificationConfig.passiveLivenessThreshold) {
          // Never count an inconclusive frame or retain earlier passes.
          // The existing session deadline still applies.
          reset();
          lastReason = 'Face authenticity could not be verified.';
          debugPrint('Attendance: inconclusive live frame; restarting verification sequence.');
          return;
        }
        onStageChanged(VerificationStage.faceContinuity);
        final embedding = await continuity.generateFromImage(image, box, normalizedFrame: normalized);
        if (expired()) return;
        for (final old in embeddings) {
          final similarity = continuity.calculateSimilarity(old, embedding);
          debugPrint('Attendance continuity: ${similarity.toStringAsFixed(4)}');
          if (!continuity.isSameFace(similarity)) {
            finish(false, 'Face identity changed or could not be verified.'); return;
          }
          minSimilarity = math.min(minSimilarity, similarity);
        }
        embeddings.add(embedding); scores.add(live.liveScore);
        debugPrint('Attendance verified frames: ${embeddings.length}/3');
        if (embeddings.length >= 3) {
          if (AttendanceImageConfig.enabled) {
            attendanceImage = await const AttendanceImageService().prepareImage(
              sourceImage: image,
              faceBoundingBox: box,
              capturedAt: capturedAt,
            );
          }
          if (expired()) return;
          finish(true, 'Face verified.');
        }
      } catch (e, stack) {
        debugPrint('Attendance frame error: $e\n$stack');
        finish(false, 'Unable to process camera verification.');
      }
    }
    final timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (cancelled()) finish(false, 'Verification cancelled.', cancel: true);
      else if (clock.elapsedMilliseconds >= 12000) finish(false, lastReason);
    });
    try {
      onStageChanged(VerificationStage.detectingFace);
      await prepare(controller);
      _consumer = (frame) {
        if (expired() || processing != null || clock.elapsedMilliseconds-lastSample < 200) return;
        lastSample = clock.elapsedMilliseconds;
        processing = process(frame).whenComplete(() { processing = null; });
      };
      return await done.future;
    } finally {
      timer.cancel();
      _consumer = null;
      await processing;
    }
  }

  double _area(Rect r) => r.width*r.height;
  // Laplacian variance on a fixed-size face crop, not the background.
  (double,double) _quality(img.Image image, Rect box) {
    final crop = img.copyResize(img.copyCrop(image, x: box.left.floor(), y: box.top.floor(),
      width: box.width.floor(), height: box.height.floor()), width: 96, height: 96);
    double gray(int x,int y) { final p = crop.getPixel(x,y); return .299*p.r+.587*p.g+.114*p.b; }
    double sum=0, squared=0, brightness=0; int n=0;
    for (int y=1;y<95;y++) { for(int x=1;x<95;x++) {
      final c=gray(x,y); final l=gray(x-1,y)+gray(x+1,y)+gray(x,y-1)+gray(x,y+1)-4*c;
      sum+=l; squared+=l*l; brightness+=c; n++;
    }}
    return (squared/n-(sum/n)*(sum/n), brightness/n);
  }
}
