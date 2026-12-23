import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../models/delivery_address.dart';
import '../providers/addresses_provider.dart';
import '../providers/app_bootstrap_provider.dart';
import 'map_location_picker_sheet.dart';

/// Clean bottom sheet allowing customers to:
/// 1. Detect their current GPS location (with permission prompt) for live Bolt Send delivery
/// 2. Search an apartment, business, mall, or pin on the interactive map
/// 3. Switch to Free Counter Pickup at China Centre, Ngong Road
class DeliveryLocationSheet extends ConsumerStatefulWidget {
  const DeliveryLocationSheet({
    super.key,
    this.isAutoPrompt = false,
  });

  final bool isAutoPrompt;

  static Future<void> show(
    BuildContext context, {
    bool isAutoPrompt = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => DeliveryLocationSheet(isAutoPrompt: isAutoPrompt),
    );
  }

  @override
  ConsumerState<DeliveryLocationSheet> createState() =>
      _DeliveryLocationSheetState();
}

class _DeliveryLocationSheetState extends ConsumerState<DeliveryLocationSheet> {
  bool _locatingGps = false;
  String? _errorMessage;

  Future<void> _useCurrentGpsLocation() async {
    setState(() {
      _locatingGps = true;
      _errorMessage = null;
    });
    try {
      final picked = await MapLocationPickerScreen.detectCurrentLocation();
      if (!mounted) return;
      final saved = ref.read(addressesProvider.notifier).saveFromPickedLocation(
            picked,
            label: 'My Current Location',
          );
      await ref.read(appBootstrapProvider.notifier).setDeliveryPreference(
            'delivery',
          );
      await ref.read(appBootstrapProvider.notifier).markLocationPromptSeen();
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: LutonColors.primaryGreenDark,
            content: Text(
              'Delivering to ${saved.area.isNotEmpty ? saved.area : saved.estate} (${picked.distanceKm.toStringAsFixed(1)} km from Luton Pharmacy)',
            ),
          ),
        );
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _locatingGps = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _locatingGps = false;
        _errorMessage =
            'Could not read your GPS location right now. You can search your building or pin on the map instead.';
      });
    }
  }

  Future<void> _openMapSearchPicker() async {
    final defaultAddr = ref.read(defaultAddressProvider);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(appBootstrapProvider.notifier).markLocationPromptSeen();
    if (!mounted) return;

    final picked = await MapLocationPickerScreen.show(
      context,
      initialLatitude: defaultAddr?.latitude,
      initialLongitude: defaultAddr?.longitude,
      initialAddressLabel: defaultAddr?.estate,
    );
    if (picked == null || !mounted) return;

    final saved = ref.read(addressesProvider.notifier).saveFromPickedLocation(
          picked,
          label: 'Pinned Delivery Location',
        );
    await ref.read(appBootstrapProvider.notifier).setDeliveryPreference(
          'delivery',
        );
    if (!mounted) return;
    navigator.pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: LutonColors.primaryGreenDark,
          content: Text(
            'Delivery location updated: ${saved.area.isNotEmpty ? saved.area : saved.estate}',
          ),
        ),
      );
  }

  Future<void> _selectCounterPickup() async {
    await ref.read(appBootstrapProvider.notifier).setDeliveryPreference(
          'pickup',
        );
    await ref.read(appBootstrapProvider.notifier).markLocationPromptSeen();
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: LutonColors.primaryGreenDark,
          content: Text(
            'Counter Pickup selected — China Centre, Ngong Road (Free)',
          ),
        ),
      );
  }

  Future<void> _selectSavedAddress(DeliveryAddress address) async {
    ref.read(addressesProvider.notifier).setDefault(address.id);
    await ref.read(appBootstrapProvider.notifier).setDeliveryPreference(
          'delivery',
        );
    await ref.read(appBootstrapProvider.notifier).markLocationPromptSeen();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bootstrap = ref.watch(appBootstrapProvider);
    final addresses = ref.watch(addressesProvider);
    final isPickupSelected = bootstrap.deliveryPreference == 'pickup';

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          12,
          18,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: LutonColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: LutonColors.primaryGreenTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.my_location_rounded,
                      color: LutonColors.primaryGreenDark,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.isAutoPrompt
                              ? 'Allow Location for Bolt Delivery'
                              : 'Choose Delivery or Pickup',
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Dispatched from Luton Hospital Pharmacy, China Centre, Ngong Rd',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: LutonColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.isAutoPrompt)
                    TextButton(
                      onPressed: () async {
                        await ref
                            .read(appBootstrapProvider.notifier)
                            .markLocationPromptSeen();
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      child: const Text(
                        'Later',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: LutonColors.inkMuted,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              if (_errorMessage != null) ...[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 17,
                        color: LutonColors.accentRed,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Primary CTA: Allow GPS / Use My Current Location
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _locatingGps ? null : _useCurrentGpsLocation,
                  style: FilledButton.styleFrom(
                    backgroundColor: LutonColors.primaryGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  icon: _locatingGps
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.gps_fixed_rounded, size: 19),
                  label: Text(
                    _locatingGps
                        ? 'Detecting your GPS location...'
                        : 'Use My Current Location (GPS)',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Secondary Option: Search Apartment, Business or Pin on Map
              _LocationOptionTile(
                icon: Icons.map_outlined,
                iconBg: const Color(0xFFEFF6FF),
                iconColor: const Color(0xFF1D4ED8),
                title: 'Search Apartment, Business or Pin on Map',
                subtitle:
                    'Find your estate, plaza, office or hospital pin for exact Bolt Send fare',
                onTap: _openMapSearchPicker,
              ),
              const SizedBox(height: 10),

              // Third Option: Free Counter Pickup
              _LocationOptionTile(
                icon: Icons.storefront_rounded,
                iconBg: LutonColors.primaryGreenTint,
                iconColor: LutonColors.primaryGreenDark,
                title: 'Counter Pickup — China Centre, Ngong Rd',
                subtitle: 'Free pickup • Ready in 15 mins • Open 24/7',
                selected: isPickupSelected,
                badgeText: 'FREE',
                onTap: _selectCounterPickup,
              ),

              if (addresses.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text(
                  'Saved Delivery Locations',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: LutonColors.inkSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                ...addresses.map(
                  (addr) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _LocationOptionTile(
                      icon: Icons.location_on_rounded,
                      iconBg: const Color(0xFFF1F5F9),
                      iconColor: LutonColors.inkPrimary,
                      title: addr.area.isNotEmpty ? addr.area : addr.estate,
                      subtitle: addr.formattedLine,
                      selected: !isPickupSelected && addr.isDefault,
                      onTap: () => _selectSavedAddress(addr),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LocationOptionTile extends StatelessWidget {
  const _LocationOptionTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.selected = false,
    this.badgeText,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool selected;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? LutonColors.primaryGreenTint.withValues(alpha: 0.45) : Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: BorderSide(
          color: selected ? LutonColors.primaryGreen : LutonColors.hairline,
          width: selected ? 1.4 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 19),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: LutonColors.inkPrimary,
                            ),
                          ),
                        ),
                        if (badgeText != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: LutonColors.primaryGreen,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              badgeText!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: LutonColors.inkMuted,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.chevron_right_rounded,
                color: selected
                    ? LutonColors.primaryGreen
                    : LutonColors.inkMuted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
