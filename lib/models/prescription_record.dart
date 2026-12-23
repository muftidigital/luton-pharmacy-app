import 'package:flutter/foundation.dart';

typedef PrescriptionDto = PrescriptionRecord;

enum PrescriptionStatus {
  pending,
  approved,
  needsClarification,
  rejected,
  dispensed,
}

extension PrescriptionStatusLabel on PrescriptionStatus {
  String get label => switch (this) {
        PrescriptionStatus.pending => 'Pending Verification',
        PrescriptionStatus.approved => 'Approved',
        PrescriptionStatus.needsClarification => 'Needs Clarification',
        PrescriptionStatus.rejected => 'Rejected',
        PrescriptionStatus.dispensed => 'Dispensed',
      };

  static PrescriptionStatus fromApi(String? raw) {
    return switch ((raw ?? '').trim().toLowerCase()) {
      'approved' => PrescriptionStatus.approved,
      'needs_clarification' || 'needsclarification' =>
        PrescriptionStatus.needsClarification,
      'rejected' => PrescriptionStatus.rejected,
      'dispensed' => PrescriptionStatus.dispensed,
      _ => PrescriptionStatus.pending,
    };
  }
}

@immutable
class PrescriptionRecord {
  const PrescriptionRecord({
    required this.id,
    String? prescriptionNumber,
    required this.filePath,
    this.fileUrl,
    required this.fileName,
    required this.uploadedAt,
    this.reviewedAt,
    this.orderId,
    required this.status,
    this.patientNote = '',
    this.prescriberNote = '',
    this.pharmacistComment,
    this.linkedProductIds = const [],
  }) : prescriptionNumber = prescriptionNumber ?? id;

  final String id;
  final String prescriptionNumber;
  final String filePath;
  final String? fileUrl;
  final String fileName;
  final DateTime uploadedAt;
  final DateTime? reviewedAt;
  final String? orderId;
  final PrescriptionStatus status;
  final String patientNote;
  final String prescriberNote;
  final String? pharmacistComment;
  final List<String> linkedProductIds;

  /// Laravel schema aliases.
  String? get pharmacistNote => pharmacistComment;
  DateTime get createdAt => uploadedAt;

  /// Effective attachment path/URL used when linking to cart/order Rx items.
  String get effectiveFileRef =>
      (fileUrl != null && fileUrl!.trim().isNotEmpty) ? fileUrl! : filePath;

  bool get isUsableForCheckout =>
      status == PrescriptionStatus.approved ||
      status == PrescriptionStatus.pending;

  factory PrescriptionRecord.fromJson(Map<String, dynamic> json) {
    final idStr = (json['id'] ?? '').toString();
    final rxNumber =
        (json['prescription_number'] ?? (idStr.isNotEmpty ? idStr : 'RX-NEW'))
            .toString();
    final url = (json['file_url'] ?? json['file_path'] ?? '').toString();
    final name = (json['file_name'] ??
            (url.isNotEmpty ? url.split('/').last : '$rxNumber.jpg'))
        .toString();

    final createdRaw = json['created_at']?.toString();
    final parsedDate =
        createdRaw != null ? DateTime.tryParse(createdRaw) : null;

    final rawProducts = json['linked_product_ids'] ?? json['product_ids'];
    final productIds = rawProducts is List
        ? rawProducts.map((e) => e.toString()).toList()
        : const <String>[];

    return PrescriptionRecord(
      id: idStr.isNotEmpty ? idStr : rxNumber,
      prescriptionNumber: rxNumber,
      filePath: url.isNotEmpty ? url : 'api://prescription/$rxNumber',
      fileUrl: url.isNotEmpty ? url : null,
      fileName: name,
      uploadedAt: parsedDate ?? DateTime.now(),
      status: PrescriptionStatusLabel.fromApi(json['status']?.toString()),
      patientNote: (json['patient_note'] ?? json['notes'] ?? '').toString(),
      prescriberNote:
          (json['prescriber_note'] ?? json['prescriber_name'] ?? '').toString(),
      pharmacistComment: json['pharmacist_note']?.toString() ??
          json['pharmacist_comment']?.toString(),
      linkedProductIds: productIds,
    );
  }

  PrescriptionRecord copyWith({
    String? id,
    String? prescriptionNumber,
    String? filePath,
    String? fileUrl,
    String? fileName,
    DateTime? uploadedAt,
    PrescriptionStatus? status,
    String? patientNote,
    String? prescriberNote,
    String? pharmacistComment,
    List<String>? linkedProductIds,
  }) {
    return PrescriptionRecord(
      id: id ?? this.id,
      prescriptionNumber: prescriptionNumber ?? this.prescriptionNumber,
      filePath: filePath ?? this.filePath,
      fileUrl: fileUrl ?? this.fileUrl,
      fileName: fileName ?? this.fileName,
      uploadedAt: uploadedAt ?? this.uploadedAt,
      status: status ?? this.status,
      patientNote: patientNote ?? this.patientNote,
      prescriberNote: prescriberNote ?? this.prescriberNote,
      pharmacistComment: pharmacistComment ?? this.pharmacistComment,
      linkedProductIds: linkedProductIds ?? this.linkedProductIds,
    );
  }
}
