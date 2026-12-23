import 'package:flutter/foundation.dart';

@immutable
class DeliveryAddress {
  const DeliveryAddress({
    required this.id,
    required this.label,
    required this.recipientName,
    required this.phone,
    required this.estate,
    required this.landmark,
    this.county = 'Nairobi',
    this.town = 'Nairobi',
    this.area = '',
    this.city = 'Nairobi',
    this.latitude,
    this.longitude,
    this.isDefault = false,
  });

  final String id;
  final String label;
  final String recipientName;
  final String phone;
  final String estate;
  final String landmark;
  final String county;
  final String town;
  final String area;
  final String city;
  final double? latitude;
  final double? longitude;
  final bool isDefault;

  bool get hasCoordinates => latitude != null && longitude != null;

  String get coordinatesLabel => hasCoordinates
      ? '${latitude!.toStringAsFixed(5)}, ${longitude!.toStringAsFixed(5)}'
      : '';

  // Section 4 schema aliases
  String get fullName => recipientName;
  String get addressLine => estate;

  String get formattedLine =>
      landmark.trim().isNotEmpty ? '$estate, $county • $landmark' : '$estate, $county';

  DeliveryAddress copyWith({
    String? id,
    String? label,
    String? recipientName,
    String? phone,
    String? estate,
    String? landmark,
    String? county,
    String? town,
    String? area,
    String? city,
    double? latitude,
    double? longitude,
    bool? isDefault,
  }) {
    return DeliveryAddress(
      id: id ?? this.id,
      label: label ?? this.label,
      recipientName: recipientName ?? this.recipientName,
      phone: phone ?? this.phone,
      estate: estate ?? this.estate,
      landmark: landmark ?? this.landmark,
      county: county ?? this.county,
      town: town ?? this.town,
      area: area ?? this.area,
      city: city ?? this.city,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      isDefault: isDefault ?? this.isDefault,
    );
  }
}
