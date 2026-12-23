import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/prescription_record.dart';
import '../repositories/prescription_repository.dart';
import 'auth_provider.dart';

final prescriptionRepositoryProvider = Provider<PrescriptionRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return PrescriptionRepository(apiClient: apiClient);
});

class PrescriptionsNotifier extends Notifier<List<PrescriptionRecord>> {
  @override
  List<PrescriptionRecord> build() => const <PrescriptionRecord>[];

  PrescriptionRepository get _repo => ref.read(prescriptionRepositoryProvider);

  /// Refreshes prescriptions from `GET /prescriptions` when authenticated.
  Future<void> refreshPrescriptions() async {
    final remote = await _repo.fetchPrescriptions();
    if (remote != null) {
      state = remote;
    }
  }

  /// Uploads via multipart `POST /prescriptions`, then refreshes the list.
  Future<PrescriptionRecord> uploadPrescription({
    required String filePath,
    required String fileName,
    String patientNote = '',
    String prescriberNote = '',
    List<String> linkedProductIds = const [],
  }) async {
    final result = await _repo.uploadPrescription(
      filePath: filePath,
      fileName: fileName,
      patientNote: patientNote,
      prescriberNote: prescriberNote,
      linkedProductIds: linkedProductIds,
    );

    state = [
      result.record,
      ...state.where((rx) => rx.id != result.record.id),
    ];

    if (result.isFromApi) {
      await refreshPrescriptions();
    }

    return result.record;
  }

  void removePrescription(String id) {
    state = state.where((rx) => rx.id != id).toList();
  }
}

final prescriptionsProvider =
    NotifierProvider<PrescriptionsNotifier, List<PrescriptionRecord>>(
  PrescriptionsNotifier.new,
);
