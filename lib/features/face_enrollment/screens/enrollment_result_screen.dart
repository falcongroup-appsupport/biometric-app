import 'package:flutter/material.dart';

import '../models/face_enrollment_result.dart';
import '../../employee_registration/models/central_registration_response.dart';
import '../models/face_capture_result.dart';

class EnrollmentResultScreen extends StatelessWidget {
  final FaceEnrollmentResult result;
  final CentralRegistrationResponse? registration;
  final String? employeeName;

  const EnrollmentResultScreen({
    super.key,
    required this.result,
    this.registration,
    this.employeeName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Biometric Report'),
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

              _buildEmployeeDetails(),

              const SizedBox(height: 20),

              _buildSectionTitle(
                'Face Capture Analysis',
              ),

              const SizedBox(height: 10),

              ...result.captures.map(
                    (capture) => _buildCaptureCard(capture),
              ),

              const SizedBox(height: 20),

              _buildSectionTitle(
                'Cross-Pose Similarity',
              ),

              const SizedBox(height: 10),

              _buildSimilarityCard(),

              const SizedBox(height: 20),

              _buildSectionTitle(
                'Biometric Technical Details',
              ),

              const SizedBox(height: 10),

              _buildTechnicalDetails(),

              const SizedBox(height: 20),

              _buildVerificationStatus(),

              const SizedBox(height: 20),

              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                },
                icon: const Icon(Icons.arrow_back),
                label: const Text(
                  'BACK TO ENROLLMENT',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                  const Color(0xFF0F172A),
                  foregroundColor: Colors.white,
                  minimumSize:
                  const Size(double.infinity, 55),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Report header

  Widget _buildHeader() {
    final completed = result.isCompleted;

    return Column(
      children: [
        Icon(
          completed
              ? Icons.check_circle
              : Icons.warning_amber,
          color: completed
              ? Colors.green
              : Colors.orange,
          size: 80,
        ),

        const SizedBox(height: 12),

        Text(
          completed
              ? 'Biometric Capture Completed'
              : 'Incomplete Capture',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 8),

        const Text(
          'Employee Biometric Analysis Report',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.grey,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  // Employee details

  Widget _buildEmployeeDetails() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _detail(
              'Employee Code',
              registration?.employeeCode ?? 'Not assigned',
            ),
            _detail('Employee Name', employeeName ?? registration?.fullName ?? 'Not provided',
            ),

            _detail(
              'Recognition Engine',
              'MobileFaceNet',
            ),

            _detail(
              'Templates Generated',
              '${result.totalTemplates}/3',
            ),

            _detail(
              'Total Feature Values',
              '${result.totalFeatures}',
            ),

            _detail(
              'Total Processing Time',
              '${result.totalProcessingTimeMs} ms',
            ),

            _detail(
              'Capture Date',
              result.enrolledAt
                  .toLocal()
                  .toString()
                  .split('.')
                  .first,
            ),
          ],
        ),
      ),
    );
  }

  // Individual face capture results

  Widget _buildCaptureCard(
      FaceCaptureResult capture,
      ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,

              leading: const CircleAvatar(
                backgroundColor: Color(0xFFDCFCE7),
                child: Icon(
                  Icons.face,
                  color: Colors.green,
                ),
              ),

              title: Text(
                '${capture.pose.name.toUpperCase()} FACE',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),

              subtitle: const Text(
                'Biometric template generated',
              ),

              trailing: const Icon(
                Icons.check_circle,
                color: Colors.green,
              ),
            ),

            const Divider(),

            _detail(
              'Yaw Angle',
              '${capture.yawAngle.toStringAsFixed(2)}°',
            ),

            _detail(
              'Pitch Angle',
              '${capture.pitchAngle.toStringAsFixed(2)}°',
            ),

            _detail(
              'Roll Angle',
              '${capture.rollAngle.toStringAsFixed(2)}°',
            ),

            _detail(
              'Detected Face Width',
              '${capture.faceWidth} px',
            ),

            _detail(
              'Detected Face Height',
              '${capture.faceHeight} px',
            ),

            _detail(
              'Embedding Dimensions',
              '${capture.embeddingDimensions}',
            ),

            _detail(
              'Processing Time',
              '${capture.processingTimeMs} ms',
            ),

            _detail(
              'Capture Status',
              'Generated',
            ),
          ],
        ),
      ),
    );
  }

  // Similarity analysis

  Widget _buildSimilarityCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ...result.poseSimilarities.entries.map(
                  (entry) {
                return Padding(
                  padding:
                  const EdgeInsets.only(bottom: 18),
                  child: Column(
                    children: [
                      _detail(
                        entry.key.toUpperCase(),
                        entry.value.toStringAsFixed(4),
                      ),

                      const SizedBox(height: 6),

                      LinearProgressIndicator(
                        value: entry.value
                            .clamp(0.0, 1.0)
                            .toDouble(),

                        minHeight: 9,

                        borderRadius:
                        BorderRadius.circular(8),

                        backgroundColor:
                        Colors.grey.shade200,

                        color: Colors.blue,
                      ),
                    ],
                  ),
                );
              },
            ),

            const Divider(),

            _detail(
              'Average Similarity',
              result.averageSimilarity
                  .toStringAsFixed(4),
            ),

            const SizedBox(height: 10),

            const Text(
              'Cosine similarity measures the '
                  'relationship between face embeddings. '
                  'It is not an identity confidence percentage.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Technical model information

  Widget _buildTechnicalDetails() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _detail(
              'Model',
              'MobileFaceNet',
            ),

            _detail(
              'Model Version',
              result.modelVersion,
            ),

            _detail(
              'Runtime',
              'TensorFlow Lite',
            ),

            _detail(
              'Face Detection',
              'Google ML Kit',
            ),

            _detail(
              'Input Resolution',
              '112 × 112',
            ),

            _detail(
              'Color Format',
              'RGB',
            ),

            _detail(
              'Tensor Layout',
              'NCHW',
            ),

            _detail(
              'Input Tensor',
              '[1, 3, 112, 112]',
            ),

            _detail(
              'Output Tensor',
              '[2, 128]',
            ),

            _detail(
              'Input Normalization',
              '0.0 - 1.0',
            ),

            _detail(
              'Embedding Normalization',
              'L2 Normalization',
            ),

            _detail(
              'Matching Algorithm',
              'Cosine Similarity',
            ),
          ],
        ),
      ),
    );
  }

  // Verification status

  Widget _buildVerificationStatus() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildSectionTitle(
              'Verification Status',
            ),

            const SizedBox(height: 12),

            _statusRow(
              'Three-Pose Capture',
              result.isCompleted
                  ? 'Completed'
                  : 'Incomplete',
              result.isCompleted,
            ),

            _statusRow(
              'Embedding Generation',
              result.isCompleted
                  ? 'Completed'
                  : 'Incomplete',
              result.isCompleted,
            ),

            _statusRow(
              'Facial Landmark Alignment',
              'Pending',
              false,
            ),

            _statusRow(
              'Identity Verification',
              'Not verified',
              false,
            ),

            _statusRow(
              'Liveness Detection',
              'Pending',
              false,
            ),

            _statusRow(
              'Central Registration',
              registration == null ? 'Not synchronized' : 'Saved',
              registration != null,
            ),

            const Divider(),

            _detail(
              'Storage Status',
              registration == null ? 'Temporary memory' : 'Central server',
            ),
            _detail('Registration status', registration?.registrationStatus ?? 'Not submitted'),
            _detail('Attendance', registration?.attendanceEnabled == true ? 'Enabled' : 'Disabled',
            ),

            const SizedBox(height: 10),

            const Text(
              'Development testing only. HR identity verification and liveness are separate from template registration.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Reusable status row

  Widget _statusRow(
      String label,
      String status,
      bool completed,
      ) {
    final color = completed
        ? Colors.green
        : Colors.orange;

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 8,
      ),
      child: Row(
        children: [
          Icon(
            completed
                ? Icons.check_circle
                : Icons.pending_outlined,
            color: color,
            size: 20,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(label),
          ),

          Text(
            status,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // Section title

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  // Reusable detail row

  Widget _detail(
      String label,
      String value,
      ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 7,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
              ),
            ),
          ),

          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
