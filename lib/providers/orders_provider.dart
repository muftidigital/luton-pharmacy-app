import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/formatters.dart';
import '../models/cart_item.dart';
import '../models/delivery_address.dart';
import '../models/delivery_quote.dart';
import '../models/pharmacy_order.dart';
import '../repositories/order_repository.dart';
import '../services/notification_service.dart';
import '../services/secure_storage_service.dart';
import 'auth_provider.dart';

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return OrderRepository(apiClient: apiClient);
});

/// Represents an unpaid / cancelled M-Pesa checkout attempt so the customer is
/// prompted inside Account / Orders (and via phone notification bar) to finish
/// paying without falsely treating it as a confirmed paid order.
@immutable
class IncompleteOrder {
  const IncompleteOrder({
    required this.orderNumber,
    required this.total,
    required this.itemCount,
    required this.mpesaPhone,
    required this.reason,
    required this.createdAt,
  });

  final String orderNumber;
  final double total;
  final int itemCount;
  final String mpesaPhone;
  final String reason;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'order_number': orderNumber,
        'total': total,
        'item_count': itemCount,
        'mpesa_phone': mpesaPhone,
        'reason': reason,
        'created_at': createdAt.toIso8601String(),
      };

  factory IncompleteOrder.fromJson(Map<String, dynamic> json) {
    return IncompleteOrder(
      orderNumber: (json['order_number'] ?? '').toString(),
      total: (json['total'] as num?)?.toDouble() ?? 0,
      itemCount: (json['item_count'] as num?)?.toInt() ?? 1,
      mpesaPhone: (json['mpesa_phone'] ?? '').toString(),
      reason: (json['reason'] ?? 'Payment was not completed').toString(),
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

class IncompleteOrdersNotifier extends Notifier<List<IncompleteOrder>> {
  @override
  List<IncompleteOrder> build() => const <IncompleteOrder>[];

  Future<void> restore() async {
    final storage = ref.read(secureStorageProvider);
    final raw = await storage.read(SecureStorageService.keyIncompleteOrders);
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final list = decoded
            .whereType<Map<String, dynamic>>()
            .map(IncompleteOrder.fromJson)
            .where((o) => o.orderNumber.isNotEmpty)
            .toList();
        state = list;
      }
    } catch (_) {
      // Ignore corrupted local cache.
    }
  }

  Future<void> _persist() async {
    final storage = ref.read(secureStorageProvider);
    final encoded = jsonEncode(state.map((o) => o.toJson()).toList());
    await storage.write(SecureStorageService.keyIncompleteOrders, encoded);
  }

  Future<void> recordIncomplete(
    IncompleteOrder entry, {
    bool scheduleNotification = true,
  }) async {
    state = [
      entry,
      ...state.where((o) => o.orderNumber != entry.orderNumber),
    ].take(5).toList();
    await _persist();

    if (scheduleNotification) {
      await LutonNotificationService.instance.scheduleIncompleteOrderReminder(
        orderNumber: entry.orderNumber,
        amountLabel: formatKsh(entry.total),
      );
    }
  }

  Future<void> dismiss(String orderNumber) async {
    state = state.where((o) => o.orderNumber != orderNumber).toList();
    await _persist();
    await LutonNotificationService.instance.cancelOrderReminder(orderNumber);
  }

  Future<void> clearAll() async {
    for (final entry in state) {
      await LutonNotificationService.instance
          .cancelOrderReminder(entry.orderNumber);
    }
    state = const [];
    await _persist();
  }
}

final incompleteOrdersProvider =
    NotifierProvider<IncompleteOrdersNotifier, List<IncompleteOrder>>(
  IncompleteOrdersNotifier.new,
);

class OrdersNotifier extends Notifier<List<PharmacyOrder>> {
  @override
  List<PharmacyOrder> build() => const <PharmacyOrder>[];

  OrderRepository get _repo => ref.read(orderRepositoryProvider);

  /// Fetches live orders from `GET /orders` when authenticated.
  Future<void> refreshOrders() async {
    try {
      final remote = await _repo.fetchOrders();
      if (remote != null) {
        state = remote;
      }
    } on FormatException {
      rethrow;
    }
  }

  /// Submits a live order to `POST /orders`.
  /// For M-Pesa STK Push, pass [addToConfirmedOrders] = false so the order is
  /// only added to confirmed orders once Safaricom confirms payment via
  /// [recordConfirmedOrder].
  Future<OrderCreateResult> submitOrder({
    required List<CartItem> items,
    required FulfilmentType fulfilmentType,
    required PaymentMethod paymentMethod,
    required double subtotal,
    required double discount,
    required double deliveryFee,
    required double total,
    String? customerName,
    String? customerEmail,
    DeliveryAddress? deliveryAddress,
    String? deliveryQuoteToken,
    String? boltCategory,
    String? mpesaPhone,
    String? promoCode,
    bool addToConfirmedOrders = true,
  }) async {
    final result = await _repo.createOrder(
      items: items,
      fulfilmentType: fulfilmentType,
      paymentMethod: paymentMethod,
      subtotal: subtotal,
      discount: discount,
      deliveryFee: deliveryFee,
      total: total,
      customerName: customerName,
      customerEmail: customerEmail,
      deliveryAddress: deliveryAddress,
      deliveryQuoteToken: deliveryQuoteToken,
      boltCategory: boltCategory,
      mpesaPhone: mpesaPhone,
      promoCode: promoCode,
    );

    if (addToConfirmedOrders) {
      recordConfirmedOrder(result.order);
    }
    return result;
  }

  void recordConfirmedOrder(PharmacyOrder order) {
    state = [
      order,
      ...state.where((o) => o.id != order.id && o.orderNumber != order.orderNumber),
    ];
  }

  Future<PaymentPollResult> checkPaymentStatus({
    required String orderNumber,
    required String checkoutRequestId,
  }) {
    return _repo.checkPaymentStatus(
      orderNumber: orderNumber,
      checkoutRequestId: checkoutRequestId,
    );
  }

  Future<DeliveryQuote> fetchDeliveryQuote({
    required FulfilmentType fulfilmentType,
    required double subtotal,
    DeliveryAddress? address,
    String? boltCategory,
  }) {
    return _repo.fetchDeliveryQuote(
      fulfilmentType: fulfilmentType,
      subtotal: subtotal,
      address: address,
      boltCategory: boltCategory,
    );
  }

  PharmacyOrder? findById(String id) {
    for (final order in state) {
      if (order.id == id || order.orderNumber == id) return order;
    }
    return null;
  }
}

final ordersProvider = NotifierProvider<OrdersNotifier, List<PharmacyOrder>>(
  OrdersNotifier.new,
);
