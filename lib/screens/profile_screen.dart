import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/auth_user.dart';
import '../models/delivery_address.dart';
import '../providers/addresses_provider.dart';
import '../providers/app_bootstrap_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/orders_provider.dart';
import '../providers/prescriptions_provider.dart';
import '../widgets/luton_assistant_sheet.dart';
import '../widgets/map_location_picker_sheet.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  void _openAddressesSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return Consumer(
          builder: (context, ref, _) {
            final addresses = ref.watch(addressesProvider);
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: LutonColors.hairline,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        const Text(
                          'Delivery Addresses',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                        const Spacer(),
                        FilledButton.icon(
                          onPressed: () {
                            Navigator.of(sheetContext).pop();
                            _pickAddressFromMap();
                          },
                          icon: const Icon(Icons.map_outlined, size: 17),
                          label: const Text('Pick on Map'),
                          style: FilledButton.styleFrom(
                            backgroundColor: LutonColors.inkPrimary,
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (addresses.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.add_location_alt_outlined,
                              size: 36,
                              color: LutonColors.inkSecondary,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'No saved delivery location yet',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Pin your exact delivery address on the map for live Bolt Send pricing.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: LutonColors.inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: () {
                                Navigator.of(sheetContext).pop();
                                _pickAddressFromMap();
                              },
                              icon: const Icon(Icons.map_rounded, size: 17),
                              label: const Text('Choose Location on Map'),
                            ),
                          ],
                        ),
                      ),
                    ...addresses.map(
                      (addr) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: const Color(0xFFF8FAFC),
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: addr.isDefault
                                  ? LutonColors.primaryGreen
                                  : LutonColors.hairline,
                            ),
                          ),
                          child: ListTile(
                          leading: Icon(
                            addr.isDefault
                                ? Icons.location_on_rounded
                                : Icons.location_on_outlined,
                            color: addr.isDefault
                                ? LutonColors.primaryGreen
                                : LutonColors.inkSecondary,
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  addr.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                              if (addr.isDefault)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: LutonColors.primaryGreenTint,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Text(
                                    'Default',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: LutonColors.primaryGreenDark,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          subtitle: Text(
                            addr.phone.isNotEmpty
                                ? '${addr.formattedLine}\n${addr.phone}'
                                : addr.formattedLine,
                            style: const TextStyle(fontSize: 12),
                          ),
                          onTap: () => ref
                              .read(addressesProvider.notifier)
                              .setDefault(addr.id),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 19,
                              color: LutonColors.inkMuted,
                            ),
                            onPressed: () => ref
                                .read(addressesProvider.notifier)
                                .deleteAddress(addr.id),
                          ),
                        ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _pickAddressFromMap() async {
    final existing = ref.read(defaultAddressProvider);
    final picked = await MapLocationPickerScreen.show(
      context,
      initialLatitude: existing?.latitude,
      initialLongitude: existing?.longitude,
      initialAddressLabel: existing?.estate,
    );
    if (picked == null || !mounted) return;

    final user = ref.read(authProvider).user;
    ref.read(addressesProvider.notifier).addAddress(
          DeliveryAddress(
            id: 'addr-${DateTime.now().millisecondsSinceEpoch}',
            label: picked.area,
            recipientName: user.isSignedIn ? user.name : 'Customer',
            phone: user.phone ?? '',
            estate: picked.addressLabel,
            landmark:
                '${picked.distanceKm.toStringAsFixed(1)} km from Luton Pharmacy',
            county: picked.county,
            town: picked.town,
            area: picked.area,
            city: picked.town,
            latitude: picked.latitude,
            longitude: picked.longitude,
            isDefault: true,
          ),
        );

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Delivery location saved: ${picked.area}')),
      );
  }

  void _openWishlistSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return Consumer(
          builder: (context, ref, _) {
            final ids = ref.watch(wishlistProvider);
            final products = ref
                .watch(catalogProvider)
                .products
                .where((p) => ids.contains(p.id))
                .toList();
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Saved Wishlist (${products.length})',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (products.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(child: Text('No saved medicines yet.')),
                      )
                    else
                      ...products.map(
                        (p) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          subtitle: Text(
                            formatKsh(p.effectivePrice),
                            style: const TextStyle(
                              color: LutonColors.accentRed,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          trailing: FilledButton(
                            onPressed: () {
                              ref.read(cartProvider.notifier).addItem(p);
                              Navigator.of(sheetContext).pop();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('${p.name} added to cart'),
                                ),
                              );
                            },
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 36),
                            ),
                            child: const Text('+ Add'),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openComplianceSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 16, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pharmacy Policies & Compliance',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: LutonColors.inkPrimary,
                ),
              ),
              SizedBox(height: 10),
              Text(
                '• Licensed by the Pharmacy & Poisons Board (PPB), Kenya — Licence ${LutonBrandInfo.licenceNumber} (${LutonBrandInfo.ppbCode}).\n'
                '• All Prescription-Only Medicines (Rx) require licensed pharmacist verification prior to dispensing.\n'
                '• Temperature-sensitive medicines are dispatched in cold-chain packs from ${LutonBrandInfo.address} via Bolt Send.\n'
                '• Patient health records and prescriptions are encrypted and handled strictly for clinical care.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: LutonColors.inkSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Delete Account?',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'This will sign you out and request removal of your Luton Hospital Pharmacy mobile account and locally saved addresses. Prescription & order records required by Kenya PPB law are retained securely per healthcare compliance.\n\nYou can also contact ${LutonBrandInfo.email} for data requests.',
          style: TextStyle(fontSize: 13, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: LutonColors.accentRed,
            ),
            child: const Text('Delete Account'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await ref.read(authProvider.notifier).deleteAccount();
    await ref.read(incompleteOrdersProvider.notifier).clearAll();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Account deletion processed and local session cleared.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final user = authState.user;
    final ordersCount = ref.watch(ordersProvider).length;
    final incompleteOrders = ref.watch(incompleteOrdersProvider);
    final rxCount = ref.watch(prescriptionsProvider).length;
    final addressesCount = ref.watch(addressesProvider).length;
    final defaultAddr = ref.watch(defaultAddressProvider);
    final wishlistCount = ref.watch(wishlistProvider).length;
    final preferredBranch = ref.watch(appBootstrapProvider).preferredBranch;
    final cartHasItems = ref.watch(cartCountProvider) > 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: LutonColors.inkPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: LutonColors.hairline),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'My Account',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkPrimary,
              ),
            ),
            Text(
              'Luton Hospital Pharmacy • PPB ${LutonBrandInfo.licenceNumber}',
              style: TextStyle(
                fontSize: 10.5,
                color: LutonColors.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => LutonAssistantSheet.show(context),
            tooltip: 'Ask Pharmacist Assistant',
            icon: const Icon(
              Icons.support_agent_outlined,
              color: LutonColors.inkPrimary,
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: LutonColors.inkPrimary,
        onRefresh: () async {
          await Future.wait<void>([
            ref.read(authProvider.notifier).refreshProfile(),
            ref.read(ordersProvider.notifier).refreshOrders(),
            ref.read(prescriptionsProvider.notifier).refreshPrescriptions(),
          ]);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            // 0. Pending / Cancelled M-Pesa Payment Reminder Card
            if (incompleteOrders.isNotEmpty) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: const Icon(
                            Icons.notifications_active_outlined,
                            color: Color(0xFFB45309),
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Incomplete Order — Action Needed',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF92400E),
                                ),
                              ),
                              Text(
                                '${incompleteOrders.first.orderNumber} • ${formatKsh(incompleteOrders.first.total)}',
                                style: const TextStyle(
                                  fontSize: 11.8,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Dismiss',
                          onPressed: () => ref
                              .read(incompleteOrdersProvider.notifier)
                              .dismiss(incompleteOrders.first.orderNumber),
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      incompleteOrders.first.reason,
                      style: const TextStyle(
                        fontSize: 12,
                        color: LutonColors.inkSecondary,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 40,
                      child: FilledButton.icon(
                        onPressed: () =>
                            context.push(cartHasItems ? '/checkout' : '/cart'),
                        style: FilledButton.styleFrom(
                          backgroundColor: LutonColors.primaryGreen,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.payments_outlined, size: 17),
                        label: const Text(
                          'Complete M-Pesa Payment',
                          style: TextStyle(
                            fontSize: 12.8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // 1. Clean White Account Header Card (replaces heavy green gradient wall)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: LutonColors.hairline),
              ),
              child: user.isSignedIn
                  ? Row(
                      children: [
                        Stack(
                          children: [
                            CircleAvatar(
                              radius: 26,
                              backgroundColor: const Color(0xFFF1F5F9),
                              child: Text(
                                user.initials,
                                style: const TextStyle(
                                  color: LutonColors.inkPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17,
                                ),
                              ),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                width: 15,
                                height: 15,
                                decoration: BoxDecoration(
                                  color: LutonColors.primaryGreen,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.check,
                                  size: 9,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: LutonColors.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user.phone ?? user.email ?? 'Signed in',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.2,
                                  color: LutonColors.inkSecondary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  user.provider == AuthProviderType.google
                                      ? 'Google Verified Account'
                                      : 'Verified Patient Account',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: LutonColors.inkSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.person_outline_rounded,
                                size: 24,
                                color: LutonColors.inkPrimary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Guest Patient',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: LutonColors.inkPrimary,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Sign in to sync prescriptions, saved map addresses & M-Pesa receipts.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: LutonColors.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: FilledButton(
                            onPressed: () => context.push('/auth'),
                            style: FilledButton.styleFrom(
                              backgroundColor: LutonColors.inkPrimary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text(
                              'Sign In / Create Account',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),

            const SizedBox(height: 14),

            // 2. Clean White My Orders Status Strip
            Container(
              padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: LutonColors.hairline),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Text(
                        'My Orders',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: LutonColors.inkPrimary,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: () => context.push('/orders'),
                        child: const Row(
                          children: [
                            Text(
                              'View All',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: LutonColors.inkSecondary,
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: LutonColors.inkSecondary,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _OrderStatusIconBtn(
                        icon: Icons.assignment_outlined,
                        label: 'Pending Rx',
                        onTap: () => context.push('/orders?tab=pending_rx'),
                      ),
                      _OrderStatusIconBtn(
                        icon: Icons.inventory_2_outlined,
                        label: 'Preparing',
                        onTap: () => context.push('/orders?tab=preparing'),
                      ),
                      _OrderStatusIconBtn(
                        icon: Icons.delivery_dining_outlined,
                        label: 'Dispatched',
                        onTap: () => context.push('/orders?tab=dispatched'),
                      ),
                      _OrderStatusIconBtn(
                        icon: Icons.check_circle_outline_rounded,
                        label: 'Delivered',
                        onTap: () => context.push('/orders?tab=delivered'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 3. Clean Delivery Location Card (Pin on Map)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: LutonColors.hairline),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.pin_drop_outlined,
                      color: LutonColors.inkPrimary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Bolt Send Delivery Location',
                          style: TextStyle(
                            fontSize: 13.2,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          defaultAddr != null
                              ? defaultAddr.formattedLine
                              : 'Pin your location on the map for live Bolt rates',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.8,
                            color: LutonColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _pickAddressFromMap,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: LutonColors.inkPrimary,
                      side: const BorderSide(color: LutonColors.hairline),
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: Text(
                      defaultAddr != null ? 'Change' : 'Pick Map',
                      style: const TextStyle(
                        fontSize: 11.8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 4. Clean Grouped Settings & Pharmacy Services Card
            Material(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: LutonColors.hairline),
              ),
              child: Column(
                children: [
                  _ProfileTile(
                    icon: Icons.receipt_long_outlined,
                    title: 'My Orders & Receipts',
                    subtitle: 'Track M-Pesa payments & Bolt Send riders',
                    badge: ordersCount > 0 ? '$ordersCount' : null,
                    onTap: () => context.push('/orders'),
                  ),
                  const Divider(height: 1, indent: 56),
                  _ProfileTile(
                    icon: Icons.medication_outlined,
                    title: 'Saved Prescriptions (Rx)',
                    subtitle: 'Upload scripts & view pharmacist notes',
                    badge: rxCount > 0 ? '$rxCount' : null,
                    onTap: () => context.push('/upload-rx'),
                  ),
                  const Divider(height: 1, indent: 56),
                  _ProfileTile(
                    icon: Icons.location_on_outlined,
                    title: 'Delivery Addresses',
                    subtitle: defaultAddr != null
                        ? defaultAddr.label
                        : 'No saved addresses yet',
                    badge: addressesCount > 0 ? '$addressesCount' : null,
                    onTap: _openAddressesSheet,
                  ),
                  const Divider(height: 1, indent: 56),
                  _ProfileTile(
                    icon: Icons.favorite_border_rounded,
                    title: 'Saved Wishlist',
                    subtitle: 'Quick reorder your favourite medicines',
                    badge: wishlistCount > 0 ? '$wishlistCount' : null,
                    onTap: _openWishlistSheet,
                  ),
                  const Divider(height: 1, indent: 56),
                  _ProfileTile(
                    icon: Icons.auto_awesome_outlined,
                    title: 'Ask Luton Pharmacy Assistant',
                    subtitle: 'Search in-stock medicines, Rx rules & help',
                    onTap: () => LutonAssistantSheet.show(context),
                  ),
                  const Divider(height: 1, indent: 56),
                  _ProfileTile(
                    icon: Icons.storefront_outlined,
                    title: 'Preferred Dispensing Branch',
                    subtitle: preferredBranch,
                    onTap: () => context.push('/region'),
                  ),
                  const Divider(height: 1, indent: 56),
                  _ProfileTile(
                    icon: Icons.verified_user_outlined,
                    title: 'PPB Compliance & Policies',
                    subtitle:
                        'Licence ${LutonBrandInfo.licenceNumber} • ${LutonBrandInfo.helpline}',
                    onTap: _openComplianceSheet,
                  ),
                  const Divider(height: 1, indent: 56),
                  _ProfileTile(
                    icon: Icons.slideshow_outlined,
                    title: 'View App Welcome Guide',
                    subtitle: 'Replay splash & onboarding intro screens',
                    onTap: () => context.push('/onboarding'),
                  ),
                ],
              ),
            ),

            if (user.isSignedIn) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await ref.read(authProvider.notifier).signOut();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Signed out successfully.')),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: LutonColors.accentRed,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFFECACA)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text(
                    'Sign Out',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton.icon(
                  onPressed: () => _confirmDeleteAccount(context),
                  style: TextButton.styleFrom(
                    foregroundColor: LutonColors.inkMuted,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 17),
                  label: const Text(
                    'Delete Account',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OrderStatusIconBtn extends StatelessWidget {
  const _OrderStatusIconBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: LutonColors.hairline),
                ),
                child: Icon(icon, size: 19, color: LutonColors.inkPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: LutonColors.inkSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Icon(icon, size: 19, color: LutonColors.inkPrimary),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 13.6,
          fontWeight: FontWeight.w700,
          color: LutonColors.inkPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11.8, color: LutonColors.inkMuted),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badge != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                badge!,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: LutonColors.inkPrimary,
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          const Icon(
            Icons.chevron_right_rounded,
            size: 19,
            color: LutonColors.inkMuted,
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}
