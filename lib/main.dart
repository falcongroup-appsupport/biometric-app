
import 'package:falcon_biometrics/core/config/api_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:camera_android/camera_android.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart';

import 'core/theme/app_theme.dart';
import 'features/authentication/screens/auth_gate.dart';
import 'features/anti_spoofing/services/anti_spoofing_model_service.dart';

Future<void> main() async {
  debugPrint('BACKEND API URL: ${ApiConfig.baseUrl}');
  WidgetsFlutterBinding.ensureInitialized();

  // ==========================================
  // ANDROID CAMERA IMPLEMENTATION
  // ==========================================

  if (defaultTargetPlatform == TargetPlatform.android) {

    CameraPlatform.instance = AndroidCamera();

    debugPrint(
      'Android Camera2 implementation selected',
    );
  }

  debugPrint(
    'Camera implementation: '
        '${CameraPlatform.instance.runtimeType}',
  );

  // ==========================================
  // ANTI-SPOOFING MODEL COMPATIBILITY TEST
  // ==========================================

  final antiSpoofingModel =
  AntiSpoofingModelService();

  try {

    await antiSpoofingModel.initialize();

    debugPrint(
      'Anti-spoofing model loaded successfully',
    );

  } catch (error) {

    debugPrint(
      'Anti-spoofing model loading failed: $error',
    );

  } finally {

    antiSpoofingModel.dispose();
  }

  // ==========================================
  // START APPLICATION
  // ==========================================

  runApp(const FalconBiometricApp());
}

class FalconBiometricApp extends StatelessWidget {

  const FalconBiometricApp({super.key});

  @override
  Widget build(BuildContext context) {

    return MaterialApp(

      title: 'Falcon Biometrics',

      debugShowCheckedModeBanner: false,

      theme: AppTheme.lightTheme,

      home: const AuthGate(),
    );
  }
}
