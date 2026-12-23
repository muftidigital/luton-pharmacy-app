import 'package:flutter/foundation.dart';

import 'cart_item.dart';
import 'delivery_address.dart';
import 'product.dart';

typedef OrderDto = PharmacyOrder;

enum FulfilmentType {
  counterPickup,
  riderDelivery,
}

enum PaymentMethod {
  mpesaStk,
  payOnPickup,
  insuranceSha,
}

enum OrderStatus {
  pendingRxReview,
  confirmed,
  packing,
  readyForPickup,
  outForDelivery,
  completed,
  cancelled,
}

extension OrderStatusLabel on OrderStatus {
  String get label => switch (this) {
        OrderStatus.pendingRxReview => 'Pending Rx Review',
        OrderStatus.confirmed => 'Confirmed',
        OrderStatus.packing => 'Pharmacist Packing',
        OrderStatus.readyForPickup => 'Ready at Counter',
        OrderStatus.outForDelivery => 'Rider Dispatched',
        OrderStatus.completed => 'Delivered / Collected',
        OrderStatus.cancelled => 'Cancelled',
      };

  static OrderStatus fromApi(String? raw) {
    return switch ((raw ?? '').trim().toLowerCase()) {
      'pending_rx' || 'pending_rx_review' || 'awaiting_prescription' =>
        OrderStatus.pendingRxReview,
      'confirmed' || 'paid' || 'processing' => OrderStatus.confirmed,
      'packing' || 'packed' || 'dispensing' => OrderStatus.packing,
      'ready' || 'ready_for_pickup' => OrderStatus.readyForPickup,
      'out_for_delivery' || 'dispatched' || 'in_transit' =>
        OrderStatus.outForDelivery,
      'completed' || 'delivered' || 'collected' => OrderStatus.completed,
      'cancelled' || 'canceled' => OrderStatus.cancelled,
      _ => OrderStatus.confirmed,
    };
  }
}

@immutable
class OrderDeliveryInfo {
  const OrderDeliveryInfo({
    required this.status,
    this.riderName,
    this.trackingNumber,
  });

  final String status;
  final String? riderName;
  final String? trackingNumber;

  factory OrderDeliveryInfo.fromJson(Map<String, dynamic> json) {
    return OrderDeliveryInfo(
      status: (json['status'] ?? 'assigned').toString(),
      riderName: json['rider_name']?.toString(),
      trackingNumber: json['tracking_number']?.toString(),
    );
  }
}

@immutable
class PharmacyOrder {
  const PharmacyOrder({
    required this.id,
    String? orderNumber,
    required this.createdAt,
    required this.items,
    required this.fulfilmentType,
    required this.paymentMethod,
    required this.status,
    this.paymentStatus = 'paid',
    required this.subtotal,
    required this.discount,
    required this.deliveryFee,
    required this.total,
    this.deliveryAddress,
    this.pickupBranch = 'Luton Hospital Pharmacy, China Centre, Ngong Road',
    this.mpesaPhone,
    this.mpesaReceipt,
    this.hasPrescriptionItems = false,
    this.delivery,
  }) : orderNumber = orderNumber ?? id;

  final String id;
  final String orderNumber;
  final DateTime createdAt;
  final List<CartItem> items;
  final FulfilmentType fulfilmentType;
  final PaymentMethod paymentMethod;
  final OrderStatus status;
  final String paymentStatus;
  final double subtotal;
  final double discount;
  final double deliveryFee;
  final double total;
  final DeliveryAddress? deliveryAddress;
  final String pickupBranch;
  final String? mpesaPhone;
  final String? mpesaReceipt;
  final bool hasPrescriptionItems;
  final OrderDeliveryInfo? delivery;

  // Laravel schema aliases
  OrderStatus get orderStatus => status;
  double get totalAmount => total;
  bool get requiresPrescription => hasPrescriptionItems;
  String? get mpesaReceiptNumber => mpesaReceipt;

  PharmacyOrder copyWithPaid({String? mpesaReceiptNumber}) {
    return PharmacyOrder(
      id: id,
      orderNumber: orderNumber,
      createdAt: createdAt,
      items: items,
      fulfilmentType: fulfilmentType,
      paymentMethod: paymentMethod,
      status: hasPrescriptionItems
          ? OrderStatus.pendingRxReview
          : OrderStatus.confirmed,
      paymentStatus: 'paid',
      subtotal: subtotal,
      discount: discount,
      deliveryFee: deliveryFee,
      total: total,
      deliveryAddress: deliveryAddress,
      pickupBranch: pickupBranch,
      mpesaPhone: mpesaPhone,
      mpesaReceipt: mpesaReceiptNumber ?? mpesaReceipt,
      hasPrescriptionItems: hasPrescriptionItems,
      delivery: delivery,
    );
  }

  int get totalUnits => items.fold(0, (sum, item) => sum + item.quantity);

  factory PharmacyOrder.fromJson(Map<String, dynamic> json) {
    final idStr = (json['id'] ?? '').toString();
    final number =
        (json['order_number'] ?? (idStr.isNotEmpty ? idStr : 'LTN-ORDER'))
            .toString();

    final createdRaw = json['created_at']?.toString();
    final createdAt =
        (createdRaw != null ? DateTime.tryParse(createdRaw) : null) ??
            DateTime.now();

    final fulfilmentRaw =
        (json['fulfilment_type'] ?? json['delivery_type'] ?? '').toString();
    final hasDeliveryObj = json['delivery'] is Map<String, dynamic>;
    final fulfilment = fulfilmentRaw.toLowerCase().contains('delivery') ||
            fulfilmentRaw.toLowerCase().contains('rider') ||
            hasDeliveryObj
        ? FulfilmentType.riderDelivery
        : FulfilmentType.counterPickup;

    final paymentMethodRaw = (json['payment_method'] ?? 'mpesa').toString();
    final paymentMethod = paymentMethodRaw.toLowerCase().contains('insurance') ||
            paymentMethodRaw.toLowerCase().contains('sha')
        ? PaymentMethod.insuranceSha
        : (paymentMethodRaw.toLowerCase().contains('cash') ||
                paymentMethodRaw.toLowerCase().contains('pickup')
            ? PaymentMethod.payOnPickup
            : PaymentMethod.mpesaStk);

    final deliveryMap = json['delivery'];
    final deliveryInfo = deliveryMap is Map<String, dynamic>
        ? OrderDeliveryInfo.fromJson(deliveryMap)
        : null;

    final rawItems = json['items'];
    final parsedItems = <CartItem>[];
    if (rawItems is List) {
      for (final entry in rawItems) {
        if (entry is Map<String, dynamic>) {
          final prodMap = entry['product'] is Map<String, dynamic>
              ? entry['product'] as Map<String, dynamic>
              : <String, dynamic>{
                  'id': entry['product_id'] ?? entry['id'] ?? 'item',
                  'name': entry['product_name'] ?? entry['name'] ?? 'Medicine',
                  'price': entry['unit_price'] ?? entry['price'] ?? 0,
                  'requires_prescription':
                      entry['requires_prescription'] ?? false,
                  'stock_quantity': 20,
                  'pack_size': entry['pack_size'] ?? '',
                };
          final product = Product.fromJson(prodMap);
          final qty = _parseInt(entry['quantity']) ?? 1;
          parsedItems.add(
            CartItem(
              product: product,
              quantity: qty > 0 ? qty : 1,
              prescriptionFilePath: entry['prescription_file_url']?.toString(),
            ),
          );
        }
      }
    }

    final addrMap = json['delivery_address'] ?? json['address'];
    DeliveryAddress? parsedAddress;
    if (addrMap is Map<String, dynamic>) {
      parsedAddress = DeliveryAddress(
        id: (addrMap['id'] ?? 'addr-api').toString(),
        label: (addrMap['label'] ?? 'Nairobi Delivery').toString(),
        recipientName: (addrMap['recipient_name'] ?? 'Patient').toString(),
        phone: (addrMap['phone'] ?? '').toString(),
        estate: (addrMap['estate'] ?? addrMap['address_line'] ?? 'Nairobi')
            .toString(),
        landmark: (addrMap['landmark'] ?? '').toString(),
        city: (addrMap['city'] ?? 'Nairobi').toString(),
      );
    }

    final subtotal = _parseDouble(json['subtotal']) ?? 0.0;
    final deliveryFee = _parseDouble(json['delivery_fee']) ?? 0.0;
    final discount = _parseDouble(json['discount_amount'] ?? json['discount']) ?? 0.0;
    final total = _parseDouble(json['total_amount'] ?? json['total']) ??
        (subtotal - discount + deliveryFee);

    return PharmacyOrder(
      id: idStr.isNotEmpty ? idStr : number,
      orderNumber: number,
      createdAt: createdAt,
      items: parsedItems,
      fulfilmentType: fulfilment,
      paymentMethod: paymentMethod,
      status: OrderStatusLabel.fromApi(
        (json['order_status'] ?? json['status'])?.toString(),
      ),
      paymentStatus: (json['payment_status'] ?? 'pending').toString(),
      subtotal: subtotal,
      discount: discount,
      deliveryFee: deliveryFee,
      total: total,
      deliveryAddress: parsedAddress,
      pickupBranch: (json['pickup_branch'] ??
              'Luton Hospital Pharmacy, China Centre, Ngong Road')
          .toString(),
      mpesaPhone: json['mpesa_phone']?.toString(),
      mpesaReceipt: json['mpesa_receipt_number']?.toString() ??
          json['mpesa_receipt']?.toString(),
      hasPrescriptionItems: _parseBool(
        json['requires_prescription'] ?? json['has_prescription_items'],
      ),
      delivery: deliveryInfo,
    );
  }

  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  static bool _parseBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final lower = value.toLowerCase();
      return lower == 'true' || lower == '1';
    }
    return false;
  }
}
