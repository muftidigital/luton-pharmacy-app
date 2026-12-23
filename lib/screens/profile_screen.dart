import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/contact_launcher.dart';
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
                          icon: const Icon(Icons.map_outlined, size: 16),
                          label: const Text('Pick on Map'),
                          style: FilledButton.styleFrom(
                            backgroundColor: LutonColors.primaryGreen,
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (addresses.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.add_location_alt_outlined,
                              size: 34,
                              color: LutonColors.primaryGreen,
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
                            dense: true,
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
                                      fontSize: 13,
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
                              style: const TextStyle(fontSize: 11.8),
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
                          dense: true,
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
                              minimumSize: const Size(0, 34),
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

  void _openCookiePreferencesSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return Consumer(
          builder: (context, ref, _) {
            final consent = ref.watch(appBootstrapProvider).cookiesConsent;
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Cookie & Storage Preferences',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: LutonColors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Essential storage keeps your cart, Bolt Send delivery location, and login token secure. Manage your preference anytime.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: LutonColors.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Current setting: ${consent == 'all' ? 'All Cookies Accepted' : (consent == 'essential' ? 'Essential Only' : 'Not Set Yet')}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: LutonColors.primaryGreenDark,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              ref
                                  .read(appBootstrapProvider.notifier)
                                  .setCookiesConsent('essential');
                              Navigator.of(sheetContext).pop();
                            },
                            child: const Text('Essential Only'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () {
                              ref
                                  .read(appBootstrapProvider.notifier)
                                  .setCookiesConsent('all');
                              Navigator.of(sheetContext).pop();
                            },
                            child: const Text('Accept All'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          ContactLauncher.openWebUrl(
                            context,
                            LutonBrandInfo.cookiePolicyUrl,
                          );
                        },
                        child: const Text('Read Full Cookie Policy'),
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
      builder: (_) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PPB Premises & Pharmacy Compliance',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: LutonColors.inkPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '• Licensed by the Pharmacy & Poisons Board (PPB), Kenya — Licence ${LutonBrandInfo.licenceNumber} (${LutonBrandInfo.ppbCode}).\n'
                '• Single Flagship Branch: ${LutonBrandInfo.address}.\n'
                '• Prescription-Only Medicines (Rx) require licensed pharmacist verification before dispensing.\n'
                '• Support: WhatsApp ${LutonBrandInfo.whatsappDisplay} • Call ${LutonBrandInfo.helpline} • ${LutonBrandInfo.email}',
                style: TextStyle(
                  fontSize: 12.6,
                  height: 1.5,
                  color: LutonColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () => ContactLauncher.openWebUrl(
                      context,
                      LutonBrandInfo.prescriptionPolicyUrl,
                    ),
                    child: const Text('Rx Policy'),
                  ),
                  OutlinedButton(
                    onPressed: () => ContactLauncher.openWebUrl(
                      context,
                      LutonBrandInfo.deliveryPolicyUrl,
                    ),
                    child: const Text('Delivery Policy'),
                  ),
                  OutlinedButton(
                    onPressed: () => ContactLauncher.openWebUrl(
                      context,
                      LutonBrandInfo.contactUrl,
                    ),
                    child: const Text('Support Page'),
                  ),
                ],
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
    final bootstrap = ref.watch(appBootstrapProvider);
    final cartHasItems = ref.watch(cartCountProvider) > 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F4),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: LutonColors.inkPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 54,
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
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkPrimary,
              ),
            ),
            Text(
              'PPB Licence ${LutonBrandInfo.licenceNumber} • Ngong Road',
              style: TextStyle(
                fontSize: 10.5,
                color: LutonColors.primaryGreenDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => ContactLauncher.openWhatsApp(context),
            tooltip: 'WhatsApp Pharmacist',
            icon: const Icon(
              Icons.chat_outlined,
              size: 21,
              color: LutonColors.primaryGreen,
            ),
          ),
          IconButton(
            onPressed: () => LutonAssistantSheet.show(context),
            tooltip: 'Ask Pharmacist Assistant',
            icon: const Icon(
              Icons.support_agent_outlined,
              size: 22,
              color: LutonColors.primaryGreenDark,
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: LutonColors.primaryGreen,
        onRefresh: () async {
          await Future.wait<void>([
            ref.read(authProvider.notifier).refreshProfile(),
            ref.read(ordersProvider.notifier).refreshOrders(),
            ref.read(prescriptionsProvider.notifier).refreshPrescriptions(),
          ]);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
          children: [
            // 0. Incomplete M-Pesa Payment Reminder (only when applicable)
            if (incompleteOrders.isNotEmpty) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.notifications_active_outlined,
                          color: Color(0xFFB45309),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Incomplete Order • ${incompleteOrders.first.orderNumber} (${formatKsh(incompleteOrders.first.total)})',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () => ref
                              .read(incompleteOrdersProvider.notifier)
                              .dismiss(incompleteOrders.first.orderNumber),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 17,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      incompleteOrders.first.reason,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: LutonColors.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 36,
                      child: FilledButton.icon(
                        onPressed: () =>
                            context.push(cartHasItems ? '/checkout' : '/cart'),
                        style: FilledButton.styleFrom(
                          backgroundColor: LutonColors.primaryGreen,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                        icon: const Icon(Icons.payments_outlined, size: 16),
                        label: const Text(
                          'Complete M-Pesa Payment',
                          style: TextStyle(
                            fontSize: 12.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // 1. Compact, Bright Account Header Card (crisp white + soft Luton green accents)
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: LutonColors.hairline),
              ),
              child: user.isSignedIn
                  ? Row(
                      children: [
                        Stack(
                          children: [
                            CircleAvatar(
                              radius: 23,
                              backgroundColor: LutonColors.primaryGreenTint,
                              child: Text(
                                user.initials,
                                style: const TextStyle(
                                  color: LutonColors.primaryGreenDark,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: LutonColors.primaryGreen,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.8,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.check,
                                  size: 8.5,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: LutonColors.inkPrimary,
                                ),
                              ),
                              Text(
                                user.phone ?? user.email ?? 'Signed in',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: LutonColors.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: LutonColors.primaryGreenTint,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            user.provider == AuthProviderType.google
                                ? 'Google'
                                : 'Verified',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: LutonColors.primaryGreenDark,
                            ),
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
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: LutonColors.primaryGreenTint,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(
                                Icons.person_outline_rounded,
                                size: 22,
                                color: LutonColors.primaryGreenDark,
                              ),
                            ),
                            const SizedBox(width: 11),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Guest Patient',
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: LutonColors.inkPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Sign in to sync prescriptions, saved map addresses & receipts.',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: LutonColors.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 11),
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 39,
                                child: FilledButton(
                                  onPressed: () => context.push('/auth'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: LutonColors.primaryGreen,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text(
                                    'Sign In',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SizedBox(
                                height: 39,
                                child: OutlinedButton(
                                  onPressed: () =>
                                      context.push('/auth?mode=register'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor:
                                        LutonColors.primaryGreenDark,
                                    side: const BorderSide(
                                      color: LutonColors.primaryGreen,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text(
                                    'Create Account',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),

            const SizedBox(height: 10),

            // 2. Compact My Orders Status Strip (pastel clinical icon tints)
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: LutonColors.hairline),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Text(
                        'My Orders',
                        style: TextStyle(
                          fontSize: 13.5,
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
                                fontSize: 11.8,
                                fontWeight: FontWeight.w700,
                                color: LutonColors.primaryGreen,
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: LutonColors.primaryGreen,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _OrderStatusIconBtn(
                        icon: Icons.assignment_outlined,
                        iconBg: const Color(0xFFFEF3C7),
                        iconColor: const Color(0xFFB45309),
                        label: 'Pending Rx',
                        onTap: () => context.push('/orders?tab=pending_rx'),
                      ),
                      _OrderStatusIconBtn(
                        icon: Icons.inventory_2_outlined,
                        iconBg: const Color(0xFFEFF6FF),
                        iconColor: const Color(0xFF1D4ED8),
                        label: 'Preparing',
                        onTap: () => context.push('/orders?tab=preparing'),
                      ),
                      _OrderStatusIconBtn(
                        icon: Icons.delivery_dining_outlined,
                        iconBg: LutonColors.primaryGreenTint,
                        iconColor: LutonColors.primaryGreenDark,
                        label: 'Dispatched',
                        onTap: () => context.push('/orders?tab=dispatched'),
                      ),
                      _OrderStatusIconBtn(
                        icon: Icons.check_circle_outline_rounded,
                        iconBg: const Color(0xFFECFDF5),
                        iconColor: const Color(0xFF047857),
                        label: 'Delivered',
                        onTap: () => context.push('/orders?tab=delivered'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // 3. Compact Bolt Send Location Row
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: LutonColors.hairline),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.pin_drop_outlined,
                      color: Color(0xFF1D4ED8),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Bolt Send Location',
                          style: TextStyle(
                            fontSize: 12.8,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                        Text(
                          defaultAddr != null
                              ? defaultAddr.formattedLine
                              : 'Pin your location on map for live Bolt rates',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.3,
                            color: LutonColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _pickAddressFromMap,
                    style: FilledButton.styleFrom(
                      backgroundColor: LutonColors.primaryGreenTint,
                      foregroundColor: LutonColors.primaryGreenDark,
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: Text(
                      defaultAddr != null ? 'Change' : 'Pick Map',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),
            const _SectionLabel('MY PHARMACY'),
            const SizedBox(height: 6),

            // 4. Compact Pharmacy Services Card
            Material(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: LutonColors.hairline),
              ),
              child: Column(
                children: [
                  _ProfileTile(
                    icon: Icons.receipt_long_outlined,
                    iconBg: LutonColors.primaryGreenTint,
                    iconColor: LutonColors.primaryGreenDark,
                    title: 'My Orders & Receipts',
                    subtitle: 'M-Pesa receipts & Bolt Send tracking',
                    badge: ordersCount > 0 ? '$ordersCount' : null,
                    onTap: () => context.push('/orders'),
                  ),
                  const Divider(height: 1, indent: 54),
                  _ProfileTile(
                    icon: Icons.medication_outlined,
                    iconBg: const Color(0xFFFEF2F2),
                    iconColor: LutonColors.accentRed,
                    title: 'Saved Prescriptions (Rx)',
                    subtitle: 'Upload scripts & view pharmacist notes',
                    badge: rxCount > 0 ? '$rxCount' : null,
                    onTap: () => context.push('/upload-rx'),
                  ),
                  const Divider(height: 1, indent: 54),
                  _ProfileTile(
                    icon: Icons.location_on_outlined,
                    iconBg: const Color(0xFFEFF6FF),
                    iconColor: const Color(0xFF1D4ED8),
                    title: 'Delivery Addresses',
                    subtitle: defaultAddr != null
                        ? defaultAddr.label
                        : 'Manage pinned Nairobi locations',
                    badge: addressesCount > 0 ? '$addressesCount' : null,
                    onTap: _openAddressesSheet,
                  ),
                  const Divider(height: 1, indent: 54),
                  _ProfileTile(
                    icon: Icons.favorite_border_rounded,
                    iconBg: const Color(0xFFFDF2F8),
                    iconColor: const Color(0xFFBE185D),
                    title: 'Saved Wishlist',
                    subtitle: 'Quick reorder your saved items',
                    badge: wishlistCount > 0 ? '$wishlistCount' : null,
                    onTap: _openWishlistSheet,
                  ),
                  const Divider(height: 1, indent: 54),
                  _ProfileTile(
                    icon: Icons.auto_awesome_outlined,
                    iconBg: const Color(0xFFFEF3C7),
                    iconColor: const Color(0xFFB45309),
                    title: 'Ask Luton Assistant',
                    subtitle: 'Search in-stock medicines & Rx guidance',
                    onTap: () => LutonAssistantSheet.show(context),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),
            const _SectionLabel('PRIVACY, POLICIES & SUPPORT'),
            const SizedBox(height: 6),

            // 5. Compact Legal, Refund, Privacy, Cookies & Support Card (Required by Apple & Google Play)
            Material(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: LutonColors.hairline),
              ),
              child: Column(
                children: [
                  _ProfileTile(
                    icon: Icons.privacy_tip_outlined,
                    iconBg: const Color(0xFFF1F5F9),
                    iconColor: const Color(0xFF334155),
                    title: 'Privacy Policy',
                    subtitle: 'pharmacy.lutonhospital.co.ke/privacy-policy',
                    onTap: () => ContactLauncher.openWebUrl(
                      context,
                      LutonBrandInfo.privacyPolicyUrl,
                    ),
                  ),
                  const Divider(height: 1, indent: 54),
                  _ProfileTile(
                    icon: Icons.assignment_return_outlined,
                    iconBg: const Color(0xFFF1F5F9),
                    iconColor: const Color(0xFF334155),
                    title: 'Returns & Refund Policy',
                    subtitle: 'Medicine returns, cancellations & refunds',
                    onTap: () => ContactLauncher.openWebUrl(
                      context,
                      LutonBrandInfo.returnsPolicyUrl,
                    ),
                  ),
                  const Divider(height: 1, indent: 54),
                  _ProfileTile(
                    icon: Icons.gavel_outlined,
                    iconBg: const Color(0xFFF1F5F9),
                    iconColor: const Color(0xFF334155),
                    title: 'Terms & Conditions',
                    subtitle: 'Patient & pharmacy dispensing terms',
                    onTap: () => ContactLauncher.openWebUrl(
                      context,
                      LutonBrandInfo.termsUrl,
                    ),
                  ),
                  const Divider(height: 1, indent: 54),
                  _ProfileTile(
                    icon: Icons.cookie_outlined,
                    iconBg: const Color(0xFFFEF3C7),
                    iconColor: const Color(0xFFB45309),
                    title: 'Cookies & Storage Preferences',
                    subtitle: bootstrap.cookiesConsent == 'all'
                        ? 'All cookies accepted • Tap to manage'
                        : (bootstrap.cookiesConsent == 'essential'
                            ? 'Essential only • Tap to manage'
                            : 'Manage cookie & privacy consent'),
                    onTap: _openCookiePreferencesSheet,
                  ),
                  const Divider(height: 1, indent: 54),
                  _ProfileTile(
                    icon: Icons.support_agent_outlined,
                    iconBg: LutonColors.primaryGreenTint,
                    iconColor: LutonColors.primaryGreenDark,
                    title: 'Contact & Support',
                    subtitle:
                        'WhatsApp ${LutonBrandInfo.whatsappDisplay} • Call ${LutonBrandInfo.helpline}',
                    onTap: () => ContactLauncher.openWebUrl(
                      context,
                      LutonBrandInfo.contactUrl,
                    ),
                  ),
                  const Divider(height: 1, indent: 54),
                  _ProfileTile(
                    icon: Icons.verified_user_outlined,
                    iconBg: LutonColors.primaryGreenTint,
                    iconColor: LutonColors.primaryGreenDark,
                    title: 'PPB Licence & Premises Proof',
                    subtitle:
                        '${LutonBrandInfo.licenceNumber} (${LutonBrandInfo.ppbCode}) • China Centre',
                    onTap: _openComplianceSheet,
                  ),
                  const Divider(height: 1, indent: 54),
                  _ProfileTile(
                    icon: Icons.slideshow_outlined,
                    iconBg: const Color(0xFFF1F5F9),
                    iconColor: const Color(0xFF475569),
                    title: 'View App Welcome Guide',
                    subtitle: 'Replay welcome intro screens',
                    onTap: () => context.push('/onboarding'),
                  ),
                ],
              ),
            ),

            if (user.isSignedIn) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 42,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await ref.read(authProvider.notifier).signOut();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Signed out successfully.'),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: LutonColors.inkPrimary,
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: LutonColors.hairline),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        icon: const Icon(Icons.logout_rounded, size: 17),
                        label: const Text(
                          'Sign Out',
                          style: TextStyle(
                            fontSize: 12.8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 42,
                      child: OutlinedButton.icon(
                        onPressed: () => _confirmDeleteAccount(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: LutonColors.accentRed,
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: Color(0xFFFECACA)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        icon: const Icon(Icons.delete_outline_rounded, size: 17),
                        label: const Text(
                          'Delete Account',
                          style: TextStyle(
                            fontSize: 12.8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10.8,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.7,
          color: LutonColors.inkMuted,
        ),
      ),
    );
  }
}

class _OrderStatusIconBtn extends StatelessWidget {
  const _OrderStatusIconBtn({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 10.2,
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
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      visualDensity: const VisualDensity(vertical: -1),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      leading: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: iconBg,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 17, color: iconColor),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 13.2,
          fontWeight: FontWeight.w700,
          color: LutonColors.inkPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11.2, color: LutonColors.inkMuted),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badge != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: LutonColors.primaryGreenTint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                badge!,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: LutonColors.primaryGreenDark,
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
          const Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: LutonColors.inkMuted,
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}
