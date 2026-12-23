import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/delivery_address.dart';

class AddressesNotifier extends Notifier<List<DeliveryAddress>> {
  @override
  List<DeliveryAddress> build() => const <DeliveryAddress>[];

  void addAddress(DeliveryAddress address) {
    final shouldBeDefault = address.isDefault || state.isEmpty;
    final updated = [
      for (final item in state)
        shouldBeDefault ? item.copyWith(isDefault: false) : item,
      address.copyWith(isDefault: shouldBeDefault),
    ];
    state = updated;
  }

  void updateAddress(DeliveryAddress address) {
    state = [
      for (final item in state)
        if (item.id == address.id)
          address
        else if (address.isDefault)
          item.copyWith(isDefault: false)
        else
          item,
    ];
  }

  void setDefault(String id) {
    state = [
      for (final item in state) item.copyWith(isDefault: item.id == id),
    ];
  }

  void deleteAddress(String id) {
    final remaining = state.where((item) => item.id != id).toList();
    if (remaining.isNotEmpty && !remaining.any((item) => item.isDefault)) {
      remaining[0] = remaining[0].copyWith(isDefault: true);
    }
    state = remaining;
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
