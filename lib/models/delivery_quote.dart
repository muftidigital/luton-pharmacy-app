import 'package:flutter/foundation.dart';

import 'pharmacy_order.dart';

/// Represents a live Bolt Send delivery option (e.g., Bolt Send Motorbike, Bolt Send Car).
@immutable
class BoltDeliveryOption {
  const BoltDeliveryOption({
    required this.key,
    required this.label,
    required this.deliveryFee,
    required this.etaSeconds,
  });

  final String key;
  final String label;
  final double deliveryFee;
  final int etaSeconds;

  int get etaMinutes => etaSeconds > 0 ? (etaSeconds / 60).ceil() : 0;

  factory BoltDeliveryOption.fromJson(Map<String, dynamic> json) {
    final fee = json['delivery_fee'] is num
        ? (json['delivery_fee'] as num).toDouble()
        : (double.tryParse((json['delivery_fee'] ?? '').toString()) ?? 0.0);
    final eta = json['eta_seconds'] is num
        ? (json['eta_seconds'] as num).toInt()
        : (int.tryParse((json['eta_seconds'] ?? '').toString()) ?? 0);
    return BoltDeliveryOption(
      key: (json['key'] ?? '').toString(),
      label: (json['label'] ?? 'Bolt Send').toString(),
      deliveryFee: fee,
      etaSeconds: eta,
    );
  }
}

@immutable
class DeliveryQuote {
  const DeliveryQuote({
    required this.fulfilmentType,
    required this.deliveryFee,
    required this.freeDeliveryThreshold,
    required this.etaText,
    required this.zoneLabel,
    this.method = 'pickup',
    this.zoneId = 'ngong_road',
    this.currency = 'KES',
    this.pricingMode = 'pickup',
    this.deliveryQuoteToken,
    this.boltCategory,
    this.boltCategoryLabel,
    this.boltOptions = const <BoltDeliveryOption>[],
    this.isFromApi = false,
  });

  final FulfilmentType fulfilmentType;
  final double deliveryFee;
  final double freeDeliveryThreshold;
  final String etaText;
  final String zoneLabel;
  final String method;
  final String zoneId;
  final String currency;
  final String pricingMode;
  final String? deliveryQuoteToken;
  final String? boltCategory;
  final String? boltCategoryLabel;
  final List<BoltDeliveryOption> boltOptions;
  final bool isFromApi;

  // Section 4 schema aliases
  double get fee => deliveryFee;
  String get zoneName => zoneLabel;
  String get etaLabel => etaText;
  bool get isFree => deliveryFee <= 0;
  bool get isBolt => pricingMode == 'bolt' || boltOptions.isNotEmpty;

  factory DeliveryQuote.fromJson(
    Map<String, dynamic> json, {
    required FulfilmentType fulfilmentType,
    required double fallbackThreshold,
  }) {
    final fee = _parseDouble(json['delivery_fee'] ?? json['fee']) ?? 0.0;
    final threshold = _parseDouble(
          json['free_delivery_threshold'] ?? json['free_threshold'],
        ) ??
        fallbackThreshold;

    final rawOptions = json['bolt_options'];
    final parsedOptions = rawOptions is List
        ? rawOptions
            .whereType<Map<String, dynamic>>()
            .map(BoltDeliveryOption.fromJson)
            .where((o) => o.key.isNotEmpty)
            .toList()
        : const <BoltDeliveryOption>[];

    final pricingMode = (json['delivery_pricing_mode'] ??
            (parsedOptions.isNotEmpty
                ? 'bolt'
                : (fulfilmentType == FulfilmentType.counterPickup
                    ? 'pickup'
                    : 'delivery')))
        .toString();

    final boltLabel = json['bolt_category_label']?.toString();

    return DeliveryQuote(
      fulfilmentType: fulfilmentType,
      deliveryFee: fee,
      freeDeliveryThreshold: threshold,
      method: (json['delivery_method'] ??
              json['method'] ??
              (fulfilmentType == FulfilmentType.counterPickup
                  ? 'pickup'
                  : 'delivery'))
          .toString(),
      zoneId: (json['zone_id'] ?? 'nairobi').toString(),
      currency: (json['currency'] ?? 'KES').toString(),
      pricingMode: pricingMode,
      deliveryQuoteToken: json['delivery_quote_token']?.toString(),
      boltCategory: json['bolt_category']?.toString(),
      boltCategoryLabel: boltLabel,
      boltOptions: parsedOptions,
      etaText: (json['eta'] ??
              json['eta_label'] ??
              json['estimated_time'] ??
              (fulfilmentType == FulfilmentType.counterPickup
                  ? 'Collect after pharmacist verification'
                  : 'Bolt Send live dispatch'))
          .toString(),
      zoneLabel: (boltLabel ??
              json['zone_name'] ??
              json['zone'] ??
              (fulfilmentType == FulfilmentType.counterPickup
                  ? 'Luton Hospital Pharmacy, China Centre, Ngong Road'
                  : 'Bolt Send Delivery'))
          .toString(),
      isFromApi: true,
    );
  }

  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }
}
