import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme.dart';
import '../providers/catalog_provider.dart';
import '../providers/notifications_provider.dart';
import '../providers/orders_provider.dart';
import '../providers/prescriptions_provider.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  NotificationCategory? _selectedFilter;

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
      ref.read(ordersProvider.notifier).refreshOrders(),
      ref.read(prescriptionsProvider.notifier).refreshPrescriptions(),
      ref.read(catalogProvider.notifier).refresh(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final allItems = ref.watch(notificationsListProvider);
    final unreadCount = ref.watch(unreadNotificationCountProvider);
    final filtered = _selectedFilter == null
        ? allItems
        : allItems.where((n) => n.category == _selectedFilter).toList();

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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Notification Centre',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkPrimary,
              ),
            ),
            Text(
              unreadCount > 0
                  ? '$unreadCount unread update${unreadCount == 1 ? '' : 's'}'
                  : 'All caught up',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: LutonColors.inkMuted,
              ),
            ),
          ],
        ),
        actions: [
          if (unreadCount > 0)
            TextButton(
              onPressed: () {
                ref.read(readNotificationsProvider.notifier).markAllRead(
                      allItems.map((e) => e.id),
                    );
              },
              child: const Text(
                'Mark all read',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: LutonColors.primaryGreenDark,
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // Filter Strip
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChip(
                    label: 'All (${allItems.length})',
                    selected: _selectedFilter == null,
                    onTap: () => setState(() => _selectedFilter = null),
                  ),
                  const SizedBox(width: 8),
                  for (final cat in [
                    NotificationCategory.orders,
                    NotificationCategory.prescriptions,
                    NotificationCategory.offers,
                  ]) ...[
                    _FilterChip(
                      label: cat.label,
                      selected: _selectedFilter == cat,
                      onTap: () => setState(() => _selectedFilter = cat),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),
          const Divider(height: 1, color: LutonColors.hairline),

          Expanded(
            child: RefreshIndicator(
              color: LutonColors.primaryGreen,
              onRefresh: _refresh,
              child: filtered.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(32),
                      children: [
                        const SizedBox(height: 48),
                        Center(
                          child: Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: LutonColors.primaryGreenTint,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: const Icon(
                              Icons.notifications_none_rounded,
                              size: 30,
                              color: LutonColors.primaryGreenDark,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'No updates in this category yet',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Order confirmations, Bolt Send rider alerts, prescription approvals, and pharmacy offers will appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            color: LutonColors.inkMuted,
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        return _NotificationCard(
                          item: item,
                          timeLabel: _relativeTime(item.timestamp),
                          onTap: () async {
                            await ref
                                .read(readNotificationsProvider.notifier)
                                .markRead(item.id);
                            if (!context.mounted) return;
                            if (item.route == '/home') {
                              context.go('/home');
                            } else {
                              context.push(item.route);
                            }
                          },
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? LutonColors.primaryGreen : const Color(0xFFF1F5F9),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : LutonColors.inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.item,
    required this.timeLabel,
    required this.onTap,
  });

  final AppNotificationItem item;
  final String timeLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, iconBg, iconColor) = switch (item.category) {
      NotificationCategory.orders => item.isUrgent
          ? (
              Icons.pending_actions_rounded,
              const Color(0xFFFEF3C7),
              const Color(0xFFB45309),
            )
          : (
              Icons.local_shipping_outlined,
              const Color(0xFFEFF6FF),
              const Color(0xFF1D4ED8),
            ),
      NotificationCategory.prescriptions => (
          Icons.medication_outlined,
          const Color(0xFFFEF2F2),
          LutonColors.accentRed,
        ),
      NotificationCategory.offers => (
          Icons.local_offer_outlined,
          const Color(0xFFFFF7ED),
          const Color(0xFFEA580C),
        ),
      NotificationCategory.account => (
          Icons.verified_outlined,
          LutonColors.primaryGreenTint,
          LutonColors.primaryGreenDark,
        ),
    };

    return Material(
      color: item.isUrgent
          ? const Color(0xFFFFFBEB)
          : (item.isRead ? Colors.white : const Color(0xFFF0FDF4)),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: item.isUrgent
              ? const Color(0xFFFCD34D)
              : (item.isRead
                  ? LutonColors.hairline
                  : LutonColors.otcBadgeBorder),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight:
                                  item.isRead ? FontWeight.w700 : FontWeight.w800,
                              color: LutonColors.inkPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              timeLabel,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: LutonColors.inkMuted,
                              ),
                            ),
                            if (!item.isRead) ...[
                              const SizedBox(width: 5),
                              Container(
                                width: 7.5,
                                height: 7.5,
                                decoration: BoxDecoration(
                                  color: item.isUrgent
                                      ? LutonColors.accentRed
                                      : LutonColors.primaryGreen,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.body,
                      style: const TextStyle(
                        fontSize: 12.2,
                        height: 1.38,
                        color: LutonColors.inkSecondary,
                      ),
                    ),
                    if (item.ctaLabel != null) ...[
                      const SizedBox(height: 9),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: item.isUrgent
                              ? LutonColors.accentRed
                              : LutonColors.primaryGreenTint,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          item.ctaLabel!,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: item.isUrgent
                                ? Colors.white
                                : LutonColors.primaryGreenDark,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
