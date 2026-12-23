import 'package:flutter/foundation.dart';

import 'product.dart';

@immutable
class CartItem {
  const CartItem({
    required this.product,
    required this.quantity,
    this.selectedVariation,
    this.prescriptionFilePath,
    this.attachedPrescriptionId,
    this.attachedPrescriptionNumber,
    this.fulfillmentMode = 'pickup',
  });

  final Product product;
  final int quantity;
  final String? selectedVariation;
  final String? prescriptionFilePath;
  final String? attachedPrescriptionId;
  final String? attachedPrescriptionNumber;
  final String fulfillmentMode;

  double get lineTotal => product.effectivePrice * quantity;

  bool get hasPrescription =>
      (prescriptionFilePath != null &&
          prescriptionFilePath!.trim().isNotEmpty) ||
      (attachedPrescriptionId != null &&
          attachedPrescriptionId!.trim().isNotEmpty);

  /// True when the item is Rx-gated and does not yet have an attached Rx script.
  bool get needsPrescriptionUpload =>
      product.requiresPrescription && !hasPrescription;

  CartItem copyWith({
    Product? product,
    int? quantity,
    String? selectedVariation,
    String? prescriptionFilePath,
    String? attachedPrescriptionId,
    String? attachedPrescriptionNumber,
    String? fulfillmentMode,
    bool clearPrescription = false,
  }) {
    return CartItem(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
      selectedVariation: selectedVariation ?? this.selectedVariation,
      prescriptionFilePath: clearPrescription
          ? null
          : (prescriptionFilePath ?? this.prescriptionFilePath),
      attachedPrescriptionId: clearPrescription
          ? null
          : (attachedPrescriptionId ?? this.attachedPrescriptionId),
      attachedPrescriptionNumber: clearPrescription
          ? null
          : (attachedPrescriptionNumber ?? this.attachedPrescriptionNumber),
      fulfillmentMode: fulfillmentMode ?? this.fulfillmentMode,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is CartItem &&
            runtimeType == other.runtimeType &&
            product == other.product &&
            quantity == other.quantity &&
            selectedVariation == other.selectedVariation &&
            prescriptionFilePath == other.prescriptionFilePath &&
            attachedPrescriptionId == other.attachedPrescriptionId &&
            fulfillmentMode == other.fulfillmentMode;
  }

  @override
  int get hashCode => Object.hash(
        product,
        quantity,
        selectedVariation,
        prescriptionFilePath,
        attachedPrescriptionId,
        fulfillmentMode,
      );
}
