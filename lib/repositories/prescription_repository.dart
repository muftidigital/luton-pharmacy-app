import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/api_config.dart';
import '../models/prescription_record.dart';
import '../services/api_client.dart';

class PrescriptionUploadResult {
  const PrescriptionUploadResult({
    required this.record,
    required this.isFromApi,
  });

  final PrescriptionRecord record;
  final bool isFromApi;
}

class PrescriptionRepository {
  PrescriptionRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<List<PrescriptionRecord>?> fetchPrescriptions() async {
    final token = await _api.readToken();
    if (token == null || token.isEmpty) return null;

    try {
      final response = await _api.get(ApiConfig.prescriptions);
      final unwrapped = ApiClient.unwrapData(response.data);
      final list = unwrapped is List
          ? unwrapped
          : (unwrapped is Map<String, dynamic> && unwrapped['data'] is List
              ? unwrapped['data'] as List
              : (unwrapped is Map<String, dynamic> &&
                      unwrapped['prescriptions'] is List
                  ? unwrapped['prescriptions'] as List
                  : null));
      if (list != null) {
        return list
            .whereType<Map<String, dynamic>>()
            .map(PrescriptionRecord.fromJson)
            .toList();
      }
    } on DioException {
      return null;
    } catch (_) {
      return null;
    }
    return null;
  }

  /// Uploads a real prescription photo/PDF directly to `POST /api/v1/prescriptions`
  /// so it lands immediately in Admin -> Prescriptions -> Awaiting Review.
  /// Never fabricates a fake local RX record when unauthenticated or offline.
  Future<PrescriptionUploadResult> uploadPrescription({
    required String filePath,
    required String fileName,
    String patientNote = '',
    String prescriberNote = '',
    List<String> linkedProductIds = const [],
  }) async {
    final token = await _api.readToken();
    if (token == null || token.trim().isEmpty) {
      throw const FormatException(
        'Please sign in first to upload your prescription so our pharmacist can verify it in your account.',
      );
    }

    final isRealFile = !kIsWeb &&
        !filePath.startsWith('demo://') &&
        !filePath.startsWith('http') &&
        File(filePath).existsSync();

    if (!isRealFile) {
      throw const FormatException(
        'Selected prescription file could not be read. Please retake or pick the image again.',
      );
    }

    final safeName = fileName.trim().isEmpty ? 'prescription.jpg' : fileName.trim();
    final multipartFile = await MultipartFile.fromFile(
      filePath,
      filename: safeName,
    );

    final combinedNotes = <String>[
      if (prescriberNote.trim().isNotEmpty)
        'Doctor/Clinic: ${prescriberNote.trim()}',
      if (patientNote.trim().isNotEmpty) 'Patient Note: ${patientNote.trim()}',
    ].join(' | ');

    final formData = FormData.fromMap(<String, dynamic>{
      // Send a single MultipartFile under 'file' matching Api\V1\PrescriptionController::store()
      'file': multipartFile,
      if (combinedNotes.isNotEmpty) 'notes': combinedNotes,
      if (linkedProductIds.isNotEmpty) 'product_ids': linkedProductIds,
    });

    try {
      final response = await _api.postMultipart(
        ApiConfig.prescriptions,
        formData: formData,
      );
      final unwrapped = ApiClient.unwrapData(response.data);
      if (unwrapped is Map<String, dynamic>) {
        final rxJson = unwrapped['prescription'] is Map<String, dynamic>
            ? unwrapped['prescription'] as Map<String, dynamic>
            : unwrapped;
        final record = PrescriptionRecord.fromJson(rxJson);
        return PrescriptionUploadResult(record: record, isFromApi: true);
      }

      throw const FormatException(
        'Unexpected server response while uploading prescription. Please retry.',
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        throw const FormatException(
          'Your session expired. Please sign in again to upload your prescription.',
        );
      }
      throw FormatException(
        ApiClient.formatNetworkError(
          e,
          fallback:
              'Could not upload prescription. Check your internet connection and image format (JPG, PNG, WEBP, PDF up to 8MB).',
        ),
      );
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException(
        'Could not upload prescription right now. Please try again.',
      );
    }
  }
}
