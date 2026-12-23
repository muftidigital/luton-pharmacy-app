import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/contact_launcher.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/pharmacy_order.dart';
import '../models/prescription_record.dart';
import '../providers/notifications_provider.dart';
import '../providers/orders_provider.dart';
import '../providers/prescriptions_provider.dart';
import '../widgets/luton_assistant_sheet.dart';

enum _InboxTab { messages, activity }

/// Dedicated Inbox tab:
/// - "Messages": direct client conversations (Pharmacy Assistant, Pharmacist WhatsApp,
///   pharmacist replies on uploaded prescriptions, 24/7 helpline).
/// - "Activity": live snapshot of what is happening (incomplete checkouts, active orders,
///   Bolt Send deliveries, prescription status), linked to the full Notification Centre.
class MessagesScreen extends ConsumerStatefulWidget {
  const MessagesScreen({super.key});

  @override
  ConsumerState<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends ConsumerState<MessagesScreen> {
  _InboxTab _activeTab = _InboxTab.messages;

  String _relativeTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    return '${diff.inDays}d ago';
  }

  Future<void> _refresh() async {
    await Future.wait<void>([
      ref.read(prescriptionsProvider.notifier).refreshPrescriptions(),
      ref.read(ordersProvider.notifier).refreshOrders(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final prescriptions = ref.watch(prescriptionsProvider);
    final orders = ref.watch(ordersProvider);
    final incompleteOrders = ref.watch(incompleteOrdersProvider);
    final unreadCount = ref.watch(unreadNotificationCountProvider);

    final activityCount =
        incompleteOrders.length + orders.length + prescriptions.length;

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
              'Inbox',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkPrimary,
              ),
            ),
            Text(
              'Messages to you & live pharmacy activity',
              style: TextStyle(
                fontSize: 11,
                color: LutonColors.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: IconButton(
              onPressed: () => context.push('/notifications'),
              tooltip: 'Notification Centre',
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: LutonColors.hairline),
                    ),
                    child: const Icon(
                      Icons.notifications_none_rounded,
                      color: LutonColors.inkPrimary,
                      size: 20,
                    ),
                  ),
                  if (unreadCount > 0)
                    Positioned(
                      right: -3,
                      top: -3,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4.5,
                          vertical: 1,
                        ),
                        constraints: const BoxConstraints(minWidth: 16),
                        decoration: BoxDecoration(
                          color: LutonColors.accentRed,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white, width: 1.3),
                        ),
                        child: Text(
                          unreadCount > 9 ? '9+' : '$unreadCount',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Clean 2-tab pill switcher: Messages | Activity
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _SegmentButton(
                      label: 'Messages',
                      icon: Icons.chat_bubble_outline_rounded,
                      selected: _activeTab == _InboxTab.messages,
                      onTap: () =>
                          setState(() => _activeTab = _InboxTab.messages),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _SegmentButton(
                      label: activityCount > 0
                          ? 'Activity ($activityCount)'
                          : 'Activity',
                      icon: Icons.bolt_rounded,
                      selected: _activeTab == _InboxTab.activity,
                      hasAlert: incompleteOrders.isNotEmpty,
                      onTap: () =>
                          setState(() => _activeTab = _InboxTab.activity),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1, color: LutonColors.hairline),

          Expanded(
            child: RefreshIndicator(
              color: LutonColors.primaryGreen,
              onRefresh: _refresh,
              child: _activeTab == _InboxTab.messages
                  ? _buildMessagesList(context, prescriptions)
                  : _buildActivityFeed(
                      context,
                      incompleteOrders: incompleteOrders,
                      orders: orders,
                      prescriptions: prescriptions,
                      unreadCount: unreadCount,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessagesList(
    BuildContext context,
    List<PrescriptionRecord> prescriptions,
  ) {
    final pharmacistReplies = prescriptions
        .where((rx) => (rx.pharmacistNote ?? '').trim().isNotEmpty)
        .toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        const Text(
          'Direct Conversations',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: LutonColors.inkSecondary,
          ),
        ),
        const SizedBox(height: 8),

        Material(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: LutonColors.hairline),
          ),
          child: Column(
            children: [
              _ConversationTile(
                icon: Icons.auto_awesome_rounded,
                iconBg: LutonColors.primaryGreenTint,
                iconColor: LutonColors.primaryGreenDark,
                title: 'Luton Pharmacy Assistant',
                subtitle:
                    'Ask about in-stock medicines, alternatives, prices, or Bolt delivery',
                tagText: 'INSTANT',
                tagBg: LutonColors.primaryGreenTint,
                tagColor: LutonColors.primaryGreenDark,
                onTap: () => LutonAssistantSheet.show(context),
              ),
              const Divider(height: 1, indent: 68),
              _ConversationTile(
                icon: Icons.chat_rounded,
                iconBg: const Color(0xFFDCFCE7),
                iconColor: const Color(0xFF15803D),
                title: 'Pharmacist Desk (WhatsApp)',
                subtitle:
                    'Live chat on ${LutonBrandInfo.whatsappDisplay} • Dosage & Rx guidance',
                tagText: '24/7',
                tagBg: const Color(0xFFDCFCE7),
                tagColor: const Color(0xFF15803D),
                onTap: () => ContactLauncher.openWhatsApp(context),
              ),
              const Divider(height: 1, indent: 68),
              _ConversationTile(
                icon: Icons.phone_in_talk_rounded,
                iconBg: const Color(0xFFEFF6FF),
                iconColor: const Color(0xFF1D4ED8),
                title: 'Call 24/7 Pharmacy Helpline',
                subtitle:
                    '${LutonBrandInfo.helpline} • China Centre, Ngong Road',
                onTap: () => ContactLauncher.callHelpline(context),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Messages From Pharmacist',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: LutonColors.inkSecondary,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => context.push('/upload-rx'),
              icon: const Icon(Icons.upload_file_rounded, size: 15),
              label: const Text('Send Rx'),
              style: TextButton.styleFrom(
                foregroundColor: LutonColors.accentRed,
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),

        if (pharmacistReplies.isEmpty)
          Material(
            color: Colors.white,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: LutonColors.hairline),
            ),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.mark_chat_unread_outlined,
                      color: LutonColors.accentRed,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'No pharmacist notes yet',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'When you upload a prescription, our licensed pharmacist’s feedback and verification updates appear directly here.',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: LutonColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          ...pharmacistReplies.map(
            (rx) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: Colors.white,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: LutonColors.hairline),
                ),
                child: InkWell(
                  onTap: () => context.push('/upload-rx'),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Rx #${rx.prescriptionNumber}',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: LutonColors.inkPrimary,
                                ),
                              ),
                            ),
                            _StatusChip(
                              label: rx.status.label,
                              color: _rxStatusColor(rx.status),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          rx.pharmacistNote!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            color: LutonColors.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _relativeTime(rx.reviewedAt ?? rx.uploadedAt),
                          style: const TextStyle(
                            fontSize: 11,
                            color: LutonColors.inkMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

        const SizedBox(height: 18),
        // Clean banner pointing to dedicated Notification Centre
        _NotificationCentreBanner(
          onTap: () => context.push('/notifications'),
        ),
      ],
    );
  }

  Widget _buildActivityFeed(
    BuildContext context, {
    required List<IncompleteOrder> incompleteOrders,
    required List<PharmacyOrder> orders,
    required List<PrescriptionRecord> prescriptions,
    required int unreadCount,
  }) {
    final hasAnyActivity = incompleteOrders.isNotEmpty ||
        orders.isNotEmpty ||
        prescriptions.isNotEmpty;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        if (incompleteOrders.isNotEmpty) ...[
          const Text(
            'Action Required',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Color(0xFFB45309),
            ),
          ),
          const SizedBox(height: 8),
          ...incompleteOrders.map(
            (inc) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: const Color(0xFFFFFBEB),
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Color(0xFFFCD34D)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.pending_actions_rounded,
                            color: Color(0xFFB45309),
                            size: 19,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Unpaid M-Pesa Order #${inc.orderNumber}',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: LutonColors.inkPrimary,
                              ),
                            ),
                          ),
                          Text(
                            formatKsh(inc.total),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: LutonColors.accentRed,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        inc.reason,
                        style: const TextStyle(
                          fontSize: 12,
                          color: LutonColors.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          FilledButton(
                            onPressed: () => context.push('/checkout'),
                            style: FilledButton.styleFrom(
                              backgroundColor: LutonColors.primaryGreen,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'Complete Payment',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () => ref
                                .read(incompleteOrdersProvider.notifier)
                                .dismiss(inc.orderNumber),
                            child: const Text(
                              'Dismiss',
                              style: TextStyle(
                                fontSize: 12,
                                color: LutonColors.inkMuted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],

        if (orders.isNotEmpty) ...[
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Live Order Activity',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: LutonColors.inkSecondary,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => context.push('/orders'),
                child: const Text(
                  'All Orders',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: LutonColors.primaryGreenDark,
                  ),
                ),
              ),
            ],
          ),
          ...orders.take(4).map(
                (order) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: Colors.white,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: LutonColors.hairline),
                    ),
                    child: InkWell(
                      onTap: () => context.push('/orders'),
                      child: Padding(
                        padding: const EdgeInsets.all(13),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(
                                Icons.local_shipping_outlined,
                                color: Color(0xFF1D4ED8),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Order #${order.orderNumber}',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: LutonColors.inkPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${order.status.label} • ${formatKsh(order.total)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: LutonColors.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              _relativeTime(order.createdAt),
                              style: const TextStyle(
                                fontSize: 11,
                                color: LutonColors.inkMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          const SizedBox(height: 8),
        ],

        if (prescriptions.isNotEmpty) ...[
          const Text(
            'Prescription Activity',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: LutonColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 8),
          ...prescriptions.take(4).map(
                (rx) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: Colors.white,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: LutonColors.hairline),
                    ),
                    child: InkWell(
                      onTap: () => context.push('/upload-rx'),
                      child: Padding(
                        padding: const EdgeInsets.all(13),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(
                                Icons.medication_outlined,
                                color: LutonColors.accentRed,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Rx #${rx.prescriptionNumber}',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: LutonColors.inkPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    rx.status.label,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: LutonColors.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              _relativeTime(rx.uploadedAt),
                              style: const TextStyle(
                                fontSize: 11,
                                color: LutonColors.inkMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
        ],

        if (!hasAnyActivity) ...[
          const SizedBox(height: 24),
          Center(
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: LutonColors.primaryGreenTint,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(
                Icons.inbox_outlined,
                size: 28,
                color: LutonColors.primaryGreenDark,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'No active orders or prescriptions yet',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: LutonColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'When you place an order or upload a prescription, live Bolt Send tracking and verification updates will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: LutonColors.inkMuted,
            ),
          ),
          const SizedBox(height: 18),
        ],

        _NotificationCentreBanner(
          unreadCount: unreadCount,
          onTap: () => context.push('/notifications'),
        ),
      ],
    );
  }

  Color _rxStatusColor(PrescriptionStatus status) => switch (status) {
        PrescriptionStatus.approved ||
        PrescriptionStatus.dispensed =>
          LutonColors.primaryGreenDark,
        PrescriptionStatus.needsClarification => const Color(0xFFB45309),
        PrescriptionStatus.rejected => LutonColors.accentRed,
        PrescriptionStatus.pending => const Color(0xFF1D4ED8),
      };
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.hasAlert = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final bool hasAlert;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      elevation: selected ? 0.5 : 0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected
                    ? LutonColors.primaryGreenDark
                    : LutonColors.inkMuted,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected
                      ? LutonColors.inkPrimary
                      : LutonColors.inkMuted,
                ),
              ),
              if (hasAlert) ...[
                const SizedBox(width: 5),
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: LutonColors.accentRed,
                    shape: BoxShape.circle,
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

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.tagText,
    this.tagBg,
    this.tagColor,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? tagText;
  final Color? tagBg;
  final Color? tagColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 21),
            ),
            const SizedBox(width: 12),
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
                            fontSize: 13.8,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                      ),
                      if (tagText != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: tagBg ?? LutonColors.primaryGreenTint,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            tagText!,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: tagColor ?? LutonColors.primaryGreenDark,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.3,
                      color: LutonColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.chevron_right_rounded,
              color: LutonColors.inkMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _NotificationCentreBanner extends StatelessWidget {
  const _NotificationCentreBanner({
    required this.onTap,
    this.unreadCount = 0,
  });

  final VoidCallback onTap;
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: LutonColors.hairline),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.notifications_active_outlined,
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
                      'Notification Centre',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: LutonColors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      unreadCount > 0
                          ? '$unreadCount unread order, Rx & deal updates'
                          : 'View all order alerts, Rx approvals & offers',
                      style: const TextStyle(
                        fontSize: 11.8,
                        color: LutonColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: LutonColors.inkMuted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
