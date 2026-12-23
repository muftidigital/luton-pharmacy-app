import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/contact_launcher.dart';
import '../core/theme.dart';
import '../models/pharmacy_order.dart';
import '../models/prescription_record.dart';
import '../providers/orders_provider.dart';
import '../providers/prescriptions_provider.dart';
import '../widgets/luton_assistant_sheet.dart';

class MessagesScreen extends ConsumerWidget {
  const MessagesScreen({super.key});

  void _showSupportDialog(BuildContext context, String channel) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                channel,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: LutonColors.inkPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Luton Hospital Licensed Pharmacists (PPB ${LutonBrandInfo.licenceNumber}) are available 24/7 at ${LutonBrandInfo.address} for dosage guidance, prescription verification, and Bolt Send delivery queries.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: LutonColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: LutonColors.hairline),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'WhatsApp: ${LutonBrandInfo.whatsappDisplay}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: LutonColors.inkPrimary,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Call 24/7: ${LutonBrandInfo.helpline} • ${LutonBrandInfo.email}',
                      style: TextStyle(
                        fontSize: 12,
                        color: LutonColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        ContactLauncher.openWhatsApp(context);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: LutonColors.primaryGreen,
                      ),
                      icon: const Icon(Icons.chat_rounded, size: 17),
                      label: const Text('WhatsApp Us'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        context.push('/upload-rx');
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: LutonColors.accentRed,
                      ),
                      child: const Text('Upload Rx'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prescriptions = ref.watch(prescriptionsProvider);
    final orders = ref.watch(ordersProvider);
    final pendingRxCount = prescriptions
        .where((rx) =>
            rx.status == PrescriptionStatus.pending ||
            rx.status == PrescriptionStatus.needsClarification)
        .length;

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
              'Messages & Rx Center',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkPrimary,
              ),
            ),
            Text(
              'Pharmacist desk • ${LutonBrandInfo.helpline}',
              style: TextStyle(
                fontSize: 11,
                color: LutonColors.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        color: LutonColors.inkPrimary,
        onRefresh: () async {
          await Future.wait<void>([
            ref.read(prescriptionsProvider.notifier).refreshPrescriptions(),
            ref.read(ordersProvider.notifier).refreshOrders(),
          ]);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            // Clean 3-column Quick Clinical Actions Strip (white cards, subtle tint icons)
            Row(
              children: [
                Expanded(
                  child: _QuickActionCard(
                    icon: Icons.upload_file_rounded,
                    iconBg: const Color(0xFFFEF2F2),
                    iconColor: LutonColors.accentRed,
                    title: 'Upload Rx',
                    subtitle: '5–10 min review',
                    onTap: () => context.push('/upload-rx'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _QuickActionCard(
                    icon: Icons.auto_awesome_rounded,
                    iconBg: const Color(0xFFF1F5F9),
                    iconColor: LutonColors.inkPrimary,
                    title: 'Ask Assistant',
                    subtitle: 'Search & help',
                    onTap: () => LutonAssistantSheet.show(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _QuickActionCard(
                    icon: Icons.support_agent_rounded,
                    iconBg: LutonColors.primaryGreenTint,
                    iconColor: LutonColors.primaryGreenDark,
                    title: 'Pharmacist',
                    subtitle: '24/7 helpline',
                    onTap: () => _showSupportDialog(
                      context,
                      '24/7 Luton Pharmacist Desk',
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),
            const Text(
              'Clinical & Order Inbox',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkSecondary,
              ),
            ),
            const SizedBox(height: 8),

            // Clean White Grouped Inbox Card
            Material(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: LutonColors.hairline),
              ),
              child: Column(
                children: [
                  _MessageHubTile(
                    icon: Icons.medication_outlined,
                    iconBg: const Color(0xFFFEF2F2),
                    iconColor: LutonColors.accentRed,
                    title: 'Rx Verification Updates',
                    subtitle: prescriptions.isNotEmpty
                        ? '${prescriptions.first.prescriptionNumber} • ${prescriptions.first.status.label}'
                        : 'Upload a prescription and track pharmacist approval',
                    badge: pendingRxCount > 0 ? '$pendingRxCount' : null,
                    badgeColor: LutonColors.accentRed,
                    onTap: () => context.push('/upload-rx'),
                  ),
                  const Divider(height: 1, indent: 68),
                  _MessageHubTile(
                    icon: Icons.local_shipping_outlined,
                    iconBg: const Color(0xFFF1F5F9),
                    iconColor: LutonColors.inkPrimary,
                    title: 'Order & Bolt Send Updates',
                    subtitle: orders.isNotEmpty
                        ? '${orders.first.orderNumber} • ${orders.first.status.label}'
                        : 'Track M-Pesa confirmation, Bolt riders & counter pickup',
                    badge: orders.isNotEmpty ? '${orders.length}' : null,
                    badgeColor: LutonColors.inkPrimary,
                    onTap: () => context.push('/orders'),
                  ),
                  const Divider(height: 1, indent: 68),
                  _MessageHubTile(
                    icon: Icons.auto_awesome_outlined,
                    iconBg: LutonColors.primaryGreenTint,
                    iconColor: LutonColors.primaryGreenDark,
                    title: 'Luton Pharmacy Assistant',
                    subtitle:
                        'Search in-stock medicines, check Rx requirements & delivery',
                    onTap: () => LutonAssistantSheet.show(context),
                  ),
                  const Divider(height: 1, indent: 68),
                  _MessageHubTile(
                    icon: Icons.local_offer_outlined,
                    iconBg: const Color(0xFFFFF7ED),
                    iconColor: const Color(0xFFEA580C),
                    title: 'Pharmacy Offers & Flash Deals',
                    subtitle: 'In-stock savings on wellness, vitamins & devices',
                    onTap: () => context.push('/flash-sales'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // Clean White Premises & Support Card
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: LutonColors.hairline),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.verified_user_outlined,
                      size: 20,
                      color: LutonColors.primaryGreenDark,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Luton Hospital Pharmacy Desk',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          '${LutonBrandInfo.address}\nPPB Licence: ${LutonBrandInfo.licenceNumber} (${LutonBrandInfo.ppbCode})\nHelpline: ${LutonBrandInfo.helpline} • ${LutonBrandInfo.email}',
                          style: TextStyle(
                            fontSize: 11.8,
                            height: 1.45,
                            color: LutonColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: LutonColors.hairline),
          ),
          child: Column(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w800,
                  color: LutonColors.inkPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: LutonColors.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageHubTile extends StatelessWidget {
  const _MessageHubTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
    this.badgeColor,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? badge;
  final Color? badgeColor;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: iconBg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.8,
                fontWeight: FontWeight.w700,
                color: LutonColors.inkPrimary,
              ),
            ),
          ),
          if (badge != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: badgeColor ?? LutonColors.inkPrimary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                badge!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12,
            color: LutonColors.inkSecondary,
          ),
        ),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: LutonColors.inkMuted,
      ),
    );
  }
}
