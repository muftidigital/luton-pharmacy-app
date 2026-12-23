import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/cart_item.dart';
import '../models/product.dart';

/// Free Nairobi rider delivery threshold in KES.
const double kFreeDeliveryThresholdKes = 2500.0;

/// Standard Nairobi / Mihango rider delivery fee in KES.
const double kStandardDeliveryFeeKes = 250.0;

@immutable
class PromoVoucher {
  const PromoVoucher({
    required this.code,
    required this.description,
    this.percentOff = 0,
    this.flatOffKes = 0,
    this.minSubtotalKes = 0,
  });

  final String code;
  final String description;
  final int percentOff;
  final double flatOffKes;
  final double minSubtotalKes;

  double computeDiscount(double subtotal) {
    if (subtotal < minSubtotalKes) return 0;
    if (percentOff > 0) {
      return (subtotal * (percentOff / 100)).roundToDouble();
    }
    return flatOffKes.clamp(0, subtotal);
  }

  static const List<PromoVoucher> availableVouchers = [
    PromoVoucher(
      code: 'LUTON10',
      description: '10% off your pharmacy order',
      percentOff: 10,
      minSubtotalKes: 500,
    ),
    PromoVoucher(
      code: 'NAIROBI200',
      description: 'KES 200 off orders above KES 1,500',
      flatOffKes: 200,
      minSubtotalKes: 1500,
    ),
  ];

  static PromoVoucher? findByCode(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final voucher in availableVouchers) {
      if (voucher.code == normalized) return voucher;
    }
    return null;
  }
}

class CartNotifier extends Notifier<List<CartItem>> {
  @override
  List<CartItem> build() => const [];

  int get cartCount => state.fold(0, (sum, item) => sum + item.quantity);

  double get cartTotal => state.fold(0.0, (sum, item) => sum + item.lineTotal);

  void addItem(
    Product product, {
    int quantity = 1,
    String? selectedVariation,
    String? prescriptionFilePath,
    String? attachedPrescriptionId,
    String? attachedPrescriptionNumber,
    String fulfillmentMode = 'pickup',
  }) {
    if (quantity <= 0 || !product.inStock) return;

    final existingIndex =
        state.indexWhere((item) => item.product.id == product.id);

    if (existingIndex == -1) {
      final clampedQty = quantity.clamp(1, product.stockQty);
      state = [
        ...state,
        CartItem(
          product: product,
          quantity: clampedQty,
          selectedVariation: selectedVariation ??
              (product.displayPackSize.isNotEmpty
                  ? product.displayPackSize
                  : null),
          prescriptionFilePath: prescriptionFilePath,
          attachedPrescriptionId: attachedPrescriptionId,
          attachedPrescriptionNumber: attachedPrescriptionNumber,
          fulfillmentMode: fulfillmentMode,
        ),
      ];
      return;
    }

    final existing = state[existingIndex];
    final nextQty = (existing.quantity + quantity).clamp(1, product.stockQty);
    final updated = existing.copyWith(
      quantity: nextQty,
      selectedVariation: selectedVariation ?? existing.selectedVariation,
      prescriptionFilePath:
          prescriptionFilePath ?? existing.prescriptionFilePath,
      attachedPrescriptionId:
          attachedPrescriptionId ?? existing.attachedPrescriptionId,
      attachedPrescriptionNumber:
          attachedPrescriptionNumber ?? existing.attachedPrescriptionNumber,
      fulfillmentMode: fulfillmentMode,
    );

    state = [
      for (int i = 0; i < state.length; i++)
        if (i == existingIndex) updated else state[i],
    ];
  }

  void removeItem(String productId) {
    state = state.where((item) => item.product.id != productId).toList();
  }

  void updateQuantity(String productId, int quantity) {
    if (quantity <= 0) {
      removeItem(productId);
      return;
    }

    state = [
      for (final item in state)
        if (item.product.id == productId)
          item.copyWith(
            quantity: quantity.clamp(1, item.product.stockQty),
          )
        else
          item,
    ];
  }

  void incrementQuantity(String productId) {
    final index = state.indexWhere((item) => item.product.id == productId);
    if (index == -1) return;
    updateQuantity(productId, state[index].quantity + 1);
  }

  void decrementQuantity(String productId) {
    final index = state.indexWhere((item) => item.product.id == productId);
    if (index == -1) return;
    updateQuantity(productId, state[index].quantity - 1);
  }

  /// Attaches a prescription image/PDF path to a specific cart item.
  void attachPrescription(String productId, String filePath) {
    if (filePath.trim().isEmpty) return;
    state = [
      for (final item in state)
        if (item.product.id == productId)
          item.copyWith(prescriptionFilePath: filePath)
        else
          item,
    ];
  }

  /// Attaches a prescription file to all Rx items currently missing one.
  void attachPrescriptionToPendingRx(String filePath) {
    if (filePath.trim().isEmpty) return;
    state = [
      for (final item in state)
        if (item.needsPrescriptionUpload)
          item.copyWith(prescriptionFilePath: filePath)
        else
          item,
    ];
  }

  void clearCart() {
    state = const [];
  }
}

class PromoVoucherNotifier extends Notifier<PromoVoucher?> {
  @override
  PromoVoucher? build() => null;

  String? applyCode(String code, double currentSubtotal) {
    final voucher = PromoVoucher.findByCode(code);
    if (voucher == null) {
      return 'Invalid code. Try LUTON10 or NAIROBI200.';
    }
    if (currentSubtotal < voucher.minSubtotalKes) {
      return 'Minimum order of KES ${voucher.minSubtotalKes.round()} required for ${voucher.code}.';
    }
    state = voucher;
    return null;
  }

  void clear() {
    state = null;
  }
}

class WishlistNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => {'luton-001', 'luton-005'};

  void toggle(String productId) {
    if (state.contains(productId)) {
      state = {...state}..remove(productId);
    } else {
      state = {...state, productId};
    }
  }
}

final cartProvider = NotifierProvider<CartNotifier, List<CartItem>>(
  CartNotifier.new,
);

final promoVoucherProvider =
    NotifierProvider<PromoVoucherNotifier, PromoVoucher?>(
  PromoVoucherNotifier.new,
);

final wishlistProvider = NotifierProvider<WishlistNotifier, Set<String>>(
  WishlistNotifier.new,
);

/// Total number of item units currently in the cart.
final cartCountProvider = Provider<int>((ref) {
  final items = ref.watch(cartProvider);
  return items.fold(0, (sum, item) => sum + item.quantity);
});

/// Total cart subtotal in KES using effective (discounted) prices.
final cartTotalProvider = Provider<double>((ref) {
  final items = ref.watch(cartProvider);
  return items.fold(0.0, (sum, item) => sum + item.lineTotal);
});

/// Total savings from discounted catalog prices.
final cartProductSavingsProvider = Provider<double>((ref) {
  final items = ref.watch(cartProvider);
  return items.fold(0.0, (sum, item) {
    final diff = item.product.price - item.product.effectivePrice;
    return sum + (diff > 0 ? diff * item.quantity : 0);
  });
});

/// Promo voucher discount computed against the current cart subtotal.
final cartPromoDiscountProvider = Provider<double>((ref) {
  final subtotal = ref.watch(cartTotalProvider);
  final voucher = ref.watch(promoVoucherProvider);
  if (voucher == null) return 0;
  return voucher.computeDiscount(subtotal);
});

/// OTC items grouped separately from prescription items.
final otcCartItemsProvider = Provider<List<CartItem>>((ref) {
  return ref
      .watch(cartProvider)
      .where((item) => !item.product.requiresPrescription)
      .toList();
});

/// Prescription-only (Rx) items grouped separately.
final rxCartItemsProvider = Provider<List<CartItem>>((ref) {
  return ref
      .watch(cartProvider)
      .where((item) => item.product.requiresPrescription)
      .toList();
});

/// True if at least one Rx-gated cart item still requires a prescription file.
final needsPrescriptionProvider = Provider<bool>((ref) {
  final items = ref.watch(cartProvider);
  return items.any((item) => item.needsPrescriptionUpload);
});
