import 'package:flutter/material.dart';

import '../config/location_config.dart';

import '../models/attendance_location.dart';
import '../models/location_validation_result.dart';

import '../services/location_service.dart';

class LocationTestScreen extends StatefulWidget {

  const LocationTestScreen({
    super.key,
  });

  @override
  State<LocationTestScreen> createState() =>
      _LocationTestScreenState();
}

class _LocationTestScreenState
    extends State<LocationTestScreen> {

  final LocationService _locationService =
  LocationService();

  LocationValidationResult? _result;

  bool _isCapturing = false;

  // ==========================================
  // CAPTURE CURRENT LOCATION
  // ==========================================

  Future<void> _captureLocation() async {

    if (_isCapturing) return;

    setState(() {
      _isCapturing = true;
      _result = null;
    });

    try {

      final result =
      await _locationService.captureLocation();

      if (!mounted) return;

      setState(() {
        _result = result;
      });

    } catch (_) {

      if (!mounted) return;

      setState(() {
        _result = LocationValidationResult.failure(
          status: LocationValidationStatus.unavailable,

          message: 'Unable to capture location',
        );
      });

    } finally {

      if (mounted) {
        setState(() {
          _isCapturing = false;
        });
      }
    }
  }

  // ==========================================
  // RESET RESULT
  // ==========================================

  void _reset() {

    if (_isCapturing) return;

    setState(() {
      _result = null;
    });
  }

  // ==========================================
  // OPEN GPS SETTINGS
  // ==========================================

  Future<void> _openLocationSettings() async {

    try {

      final opened =
      await _locationService.openLocationSettings();

      if (!mounted) return;

      if (!opened) {
        _showMessage(
          'Please enable GPS from device settings',
        );
      }

    } catch (_) {

      if (!mounted) return;

      _showMessage(
        'Unable to open location settings',
      );
    }
  }

  // ==========================================
  // OPEN APP SETTINGS
  // ==========================================

  Future<void> _openAppSettings() async {

    try {

      final opened =
      await _locationService.openAppSettings();

      if (!mounted) return;

      if (!opened) {
        _showMessage(
          'Please enable location permission manually',
        );
      }

    } catch (_) {

      if (!mounted) return;

      _showMessage(
        'Unable to open application settings',
      );
    }
  }

  // ==========================================
  // SNACKBAR MESSAGE
  // ==========================================

  void _showMessage(String message) {

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  // ==========================================
  // FORMAT DATE
  // ==========================================

  String _formatDate(DateTime value) {

    final date = value.toLocal();

    final day =
    date.day.toString().padLeft(2, '0');

    final month =
    date.month.toString().padLeft(2, '0');

    final hour =
    date.hour.toString().padLeft(2, '0');

    final minute =
    date.minute.toString().padLeft(2, '0');

    final second =
    date.second.toString().padLeft(2, '0');

    return '$day/$month/${date.year} '
        '$hour:$minute:$second';
  }

  // ==========================================
  // RESULT COLOR
  // ==========================================

  Color get _statusColor {

    if (_isCapturing) {
      return Colors.blue;
    }

    if (_result == null) {
      return Colors.blueGrey;
    }

    return _result!.isValid
        ? Colors.green
        : Colors.red;
  }

  // ==========================================
  // STATUS TITLE
  // ==========================================

  String get _statusTitle {

    if (_isCapturing) {
      return 'Capturing Location';
    }

    if (_result == null) {
      return 'Ready to Capture';
    }

    return _result!.isValid
        ? 'Location Verified'
        : 'Location Rejected';
  }

  // ==========================================
  // STATUS ICON
  // ==========================================

  IconData get _statusIcon {

    if (_result == null || _isCapturing) {
      return Icons.location_searching;
    }

    return _result!.isValid
        ? Icons.verified
        : Icons.location_disabled;
  }

  // ==========================================
  // HEADER CARD
  // ==========================================

  Widget _buildHeader() {

    final color = _statusColor;

    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(24),

      decoration: BoxDecoration(

        color: color.withValues(alpha: 0.08),

        borderRadius: BorderRadius.circular(20),

        border: Border.all(
          color: color.withValues(alpha: 0.25),
        ),
      ),

      child: Column(
        children: [

          if (_isCapturing)

            const SizedBox(
              height: 55,
              width: 55,

              child: CircularProgressIndicator(),
            )

          else

            Icon(
              _statusIcon,
              size: 64,
              color: color,
            ),

          const SizedBox(height: 16),

          Text(
            _statusTitle,

            textAlign: TextAlign.center,

            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            _isCapturing

                ? 'Getting current GPS coordinates...'

                : _result?.message ??
                'Press Capture Location to test GPS',

            textAlign: TextAlign.center,

            style: const TextStyle(
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // LOCATION DETAIL ROW
  // ==========================================

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 12,
      ),

      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [

          Icon(
            icon,
            size: 20,
            color: Colors.blueGrey,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Text(
              label,

              style: const TextStyle(
                color: Colors.grey,
              ),
            ),
          ),

          Expanded(
            child: Text(
              value,

              textAlign: TextAlign.end,

              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // LOCATION DETAILS
  // ==========================================

  Widget _buildLocationDetails(
      AttendanceLocation location,
      ) {

    final accuracyValid =
        location.accuracy.isFinite &&
            location.accuracy > 0 &&
            location.accuracy <=
                LocationConfig.maximumAccuracyMeters;

    return Card(
      elevation: 0,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),

        side: BorderSide(
          color: Colors.grey.withValues(
            alpha: 0.25,
          ),
        ),
      ),

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,

          children: [

            const Text(
              'Location Details',

              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const Divider(height: 24),

            _buildDetailRow(
              icon: Icons.my_location,
              label: 'Latitude',
              value: location.latitudeDisplay,
            ),

            const Divider(height: 1),

            _buildDetailRow(
              icon: Icons.location_on_outlined,
              label: 'Longitude',
              value: location.longitudeDisplay,
            ),

            const Divider(height: 1),

            _buildDetailRow(
              icon: Icons.gps_fixed,
              label: 'GPS Accuracy',
              value: location.accuracyDisplay,

              valueColor: accuracyValid
                  ? Colors.green
                  : Colors.red,
            ),

            const Divider(height: 1),

            _buildDetailRow(
              icon: Icons.terrain,
              label: 'Altitude',
              value: location.altitudeDisplay,
            ),

            const Divider(height: 1),

            _buildDetailRow(
              icon: Icons.security,
              label: 'Mock Location',

              value: location.isMocked
                  ? 'Detected'
                  : 'Not reported',

              valueColor: location.isMocked
                  ? Colors.red
                  : Colors.green,
            ),

            const Divider(height: 1),

            _buildDetailRow(
              icon: Icons.access_time,
              label: 'Captured At',
              value: _formatDate(
                location.capturedAt,
              ),
            ),

            const Divider(height: 1),

            _buildDetailRow(
              icon: Icons.verified_user_outlined,
              label: 'Validation',

              value: _result!.isValid
                  ? 'Passed at capture'
                  : 'Failed',

              valueColor: _result!.isValid
                  ? Colors.green
                  : Colors.red,
            ),

            const Divider(height: 24),

            const Row(
              children: [

                Icon(
                  Icons.map_outlined,
                  color: Colors.blueGrey,
                ),

                SizedBox(width: 8),

                Text(
                  'Location Address',

                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            Container(
              width: double.infinity,

              padding: const EdgeInsets.all(14),

              decoration: BoxDecoration(
                color: Colors.blueGrey.withValues(
                  alpha: 0.08,
                ),

                borderRadius:
                BorderRadius.circular(10),
              ),

              child: Text(
                location.address ??
                    'Address unavailable',
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // VALIDATION CONFIGURATION
  // ==========================================

  Widget _buildConfiguration() {

    return Card(
      elevation: 0,

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,

          children: [

            const Text(
              'Validation Configuration',

              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),

            const Divider(height: 24),

            _buildDetailRow(
              icon: Icons.gps_fixed,
              label: 'Maximum Accuracy',

              value:
              '${LocationConfig.maximumAccuracyMeters} m',
            ),

            _buildDetailRow(
              icon: Icons.timer,
              label: 'Maximum Location Age',

              value:
              '${LocationConfig.maximumLocationAge.inSeconds} sec',
            ),

            _buildDetailRow(
              icon: Icons.hourglass_bottom,
              label: 'GPS Timeout',

              value:
              '${LocationConfig.locationTimeout.inSeconds} sec',
            ),

            _buildDetailRow(
              icon: Icons.shield_outlined,
              label: 'Reject Mock GPS',

              value:
              LocationConfig.rejectMockLocation
                  ? 'Enabled'
                  : 'Disabled',
            ),

            _buildDetailRow(
              icon: Icons.map_outlined,
              label: 'Address Lookup',

              value:
              LocationConfig.enableAddressLookup
                  ? 'Enabled'
                  : 'Disabled',
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // PERMISSION AND SETTINGS ACTIONS
  // ==========================================

  Widget _buildSettingsActions() {

    final status = _result?.status;

    if (status ==
        LocationValidationStatus.serviceDisabled) {

      return OutlinedButton.icon(

        onPressed: _openLocationSettings,

        icon: const Icon(Icons.settings),

        label: const Text(
          'OPEN LOCATION SETTINGS',
        ),
      );
    }

    if (status ==
        LocationValidationStatus.permissionDeniedForever) {

      return OutlinedButton.icon(

        onPressed: _openAppSettings,

        icon: const Icon(Icons.settings_applications),

        label: const Text(
          'OPEN APP SETTINGS',
        ),
      );
    }

    return const SizedBox.shrink();
  }

  // ==========================================
  // MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {

    final location = _result?.location;

    return Scaffold(

      appBar: AppBar(
        title: const Text('GPS Location Test'),

        actions: [

          IconButton(
            tooltip: 'Reset',

            onPressed:
            _isCapturing ? null : _reset,

            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: SafeArea(

        child: SingleChildScrollView(

          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.stretch,

            children: [

              _buildHeader(),

              const SizedBox(height: 20),

              if (location != null) ...[

                _buildLocationDetails(location),

                const SizedBox(height: 16),
              ],

              _buildSettingsActions(),

              const SizedBox(height: 12),

              FilledButton.icon(

                onPressed: _isCapturing
                    ? null
                    : _captureLocation,

                icon: const Icon(
                  Icons.my_location,
                ),

                label: Text(
                  _isCapturing

                      ? 'CAPTURING LOCATION...'

                      : 'CAPTURE LOCATION',
                ),

                style: FilledButton.styleFrom(

                  padding:
                  const EdgeInsets.all(16),
                ),
              ),

              const SizedBox(height: 12),

              OutlinedButton.icon(

                onPressed:
                _isCapturing ? null : _reset,

                icon: const Icon(Icons.restart_alt),

                label: const Text('RESET'),
              ),

              const SizedBox(height: 24),

              _buildConfiguration(),

              const SizedBox(height: 16),

              const Text(
                'GPS Development Mode\n'
                    'Attendance recording is not enabled',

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
}