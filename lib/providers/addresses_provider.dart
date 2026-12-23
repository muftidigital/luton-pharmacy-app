import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/delivery_address.dart';
import '../services/secure_storage_service.dart';
import '../widgets/map_location_picker_sheet.dart';
import 'auth_provider.dart';

class AddressesNotifier extends Notifier<List<DeliveryAddress>> {
  @override
  List<DeliveryAddress> build() => const <DeliveryAddress>[];

  Future<void> restore() async {
    final storage = ref.read(secureStorageProvider);
    final raw = await storage.read(SecureStorageService.keySavedAddresses);
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final restored = <DeliveryAddress>[];
      for (final item in decoded.whereType<Map>()) {
        final map = Map<String, dynamic>.from(item);
        final id = (map['id'] ?? '').toString().trim();
        final estate = (map['estate'] ?? '').toString().trim();
        if (id.isEmpty || estate.isEmpty) continue;
        restored.add(
          DeliveryAddress(
            id: id,
            label: (map['label'] ?? 'Delivery Location').toString(),
            recipientName: (map['recipient_name'] ?? '').toString(),
            phone: (map['phone'] ?? '').toString(),
            estate: estate,
            landmark: (map['landmark'] ?? '').toString(),
            county: (map['county'] ?? 'Nairobi').toString(),
            town: (map['town'] ?? 'Nairobi').toString(),
            area: (map['area'] ?? '').toString(),
            city: (map['city'] ?? 'Nairobi').toString(),
            latitude: (map['latitude'] as num?)?.toDouble(),
            longitude: (map['longitude'] as num?)?.toDouble(),
            isDefault: map['is_default'] == true,
          ),
        );
      }
      if (restored.isNotEmpty) {
        if (!restored.any((a) => a.isDefault)) {
          restored[0] = restored[0].copyWith(isDefault: true);
        }
        state = restored;
      }
    } catch (_) {
      // Ignore malformed stored address JSON.
    }
  }

  Future<void> _persist(List<DeliveryAddress> items) async {
    final storage = ref.read(secureStorageProvider);
    final encoded = jsonEncode([
      for (final a in items)
        {
          'id': a.id,
          'label': a.label,
          'recipient_name': a.recipientName,
          'phone': a.phone,
          'estate': a.estate,
          'landmark': a.landmark,
          'county': a.county,
          'town': a.town,
          'area': a.area,
          'city': a.city,
          'latitude': a.latitude,
          'longitude': a.longitude,
          'is_default': a.isDefault,
        },
    ]);
    await storage.write(SecureStorageService.keySavedAddresses, encoded);
  }

  void addAddress(DeliveryAddress address) {
    final shouldBeDefault = address.isDefault || state.isEmpty;
    final updated = [
      for (final item in state)
        shouldBeDefault ? item.copyWith(isDefault: false) : item,
      address.copyWith(isDefault: shouldBeDefault),
    ];
    state = updated;
    _persist(updated);
  }

  /// Saves a live GPS or map-picked delivery location as the default address
  /// so Home, Profile, and Checkout stay automatically synchronized.
  DeliveryAddress saveFromPickedLocation(
    PickedMapLocation picked, {
    String label = 'Delivery Location',
  }) {
    final user = ref.read(authProvider).user;
    final cleanArea =
        picked.area.trim().isNotEmpty ? picked.area.trim() : picked.town.trim();
    final shortEstate = picked.addressLabel.trim().isNotEmpty
        ? picked.addressLabel.trim()
        : (cleanArea.isNotEmpty ? cleanArea : 'Pinned Delivery Location');

    final existingIdx = state.indexWhere((a) => a.id == 'addr-gps-current');
    final address = DeliveryAddress(
      id: existingIdx >= 0 ? state[existingIdx].id : 'addr-gps-current',
      label: label,
      recipientName: user.isSignedIn ? user.name : '',
      phone: user.phone ?? '',
      estate: shortEstate,
      landmark: picked.buildingDetails.trim(),
      county: picked.county.trim().isNotEmpty ? picked.county.trim() : 'Nairobi',
      town: picked.town.trim().isNotEmpty ? picked.town.trim() : 'Nairobi',
      area: cleanArea.isNotEmpty ? cleanArea : shortEstate,
      city: picked.town.trim().isNotEmpty ? picked.town.trim() : 'Nairobi',
      latitude: picked.latitude,
      longitude: picked.longitude,
      isDefault: true,
    );

    if (existingIdx >= 0) {
      updateAddress(address);
    } else {
      addAddress(address);
    }
    return address;
  }

  void updateAddress(DeliveryAddress address) {
    final updated = [
      for (final item in state)
        if (item.id == address.id)
          address
        else if (address.isDefault)
          item.copyWith(isDefault: false)
        else
          item,
    ];
    state = updated;
    _persist(updated);
  }

  void setDefault(String id) {
    final updated = [
      for (final item in state) item.copyWith(isDefault: item.id == id),
    ];
    state = updated;
    _persist(updated);
  }

  void deleteAddress(String id) {
    final remaining = state.where((item) => item.id != id).toList();
    if (remaining.isNotEmpty && !remaining.any((item) => item.isDefault)) {
      remaining[0] = remaining[0].copyWith(isDefault: true);
    }
    state = remaining;
    _persist(remaining);
  }
}

final addressesProvider =
    NotifierProvider<AddressesNotifier, List<DeliveryAddress>>(
  AddressesNotifier.new,
);

final defaultAddressProvider = Provider<DeliveryAddress?>((ref) {
  final addresses = ref.watch(addressesProvider);
  if (addresses.isEmpty) return null;
  for (final address in addresses) {
    if (address.isDefault) return address;
  }
  return addresses.first;
});
