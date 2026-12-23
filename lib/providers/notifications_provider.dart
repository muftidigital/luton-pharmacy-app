import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/pharmacy_order.dart';
import '../models/prescription_record.dart';
import '../services/secure_storage_service.dart';
import 'auth_provider.dart';
import 'catalog_provider.dart';
import 'orders_provider.dart';
import 'prescriptions_provider.dart';

enum NotificationCategory {
  orders,
  prescriptions,
  offers,
  account,
}

extension NotificationCategoryMeta on NotificationCategory {
  String get label => switch (this) {
        NotificationCategory.orders => 'Orders',
        NotificationCategory.prescriptions => 'Prescriptions',
        NotificationCategory.offers => 'Offers',
        NotificationCategory.account => 'Pharmacy',
      };
}

@immutable
class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    required this.timestamp,
    required this.route,
    required this.isRead,
    this.isUrgent = false,
    this.ctaLabel,
  });

  final String id;
  final NotificationCategory category;
  final String title;
  final String body;
  final DateTime timestamp;
  final String route;
  final bool isRead;
  final bool isUrgent;
  final String? ctaLabel;
}

class ReadNotificationsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => <String>{};

  Future<void> restore() async {
    final storage = ref.read(secureStorageProvider);
    final raw = await storage.read(SecureStorageService.keyReadNotificationIds);
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        state = decoded.map((e) => e.toString()).toSet();
      }
    } catch (_) {
      // Ignore malformed cache.
    }
  }

  Future<void> _persist(Set<String> ids) async {
    final storage = ref.read(secureStorageProvider);
    await storage.write(
      SecureStorageService.keyReadNotificationIds,
      jsonEncode(ids.toList()),
    );
  }

  Future<void> markRead(String id) async {
    if (state.contains(id)) return;
    final next = {...state, id};
    state = next;
    await _persist(next);
  }

  Future<void> markAllRead(Iterable<String> ids) async {
    final next = {...state, ...ids};
    state = next;
    await _persist(next);
  }
}

final readNotificationsProvider =
    NotifierProvider<ReadNotificationsNotifier, Set<String>>(
  ReadNotificationsNotifier.new,
);

/// Aggregates live notifications & updates across incomplete M-Pesa checkouts,
/// confirmed orders / Bolt Send deliveries, prescription reviews, and active offers.
final notificationsListProvider = Provider<List<AppNotificationItem>>((ref) {
  final readIds = ref.watch(readNotificationsProvider);
  final incompleteOrders = ref.watch(incompleteOrdersProvider);
  final orders = ref.watch(ordersProvider);
  final prescriptions = ref.watch(prescriptionsProvider);
  final catalog = ref.watch(catalogProvider);

  final items = <AppNotificationItem>[];

  // 1. Urgent: Unpaid / Cancelled M-Pesa orders waiting for retry
  for (final inc in incompleteOrders) {
    final id = 'inc_${inc.orderNumber}';
    items.add(
      AppNotificationItem(
        id: id,
        category: NotificationCategory.orders,
        title: 'Complete M-Pesa Payment • #${inc.orderNumber}',
        body:
            '${inc.reason} (${formatKsh(inc.total)}). Your items are still saved so you can retry payment anytime.',
        timestamp: inc.createdAt,
        route: '/checkout',
        isRead: readIds.contains(id),
        isUrgent: true,
        ctaLabel: 'Complete Payment',
      ),
    );
  }

  // 2. Live Order & Bolt Send Delivery updates
  for (final order in orders) {
    final id = 'order_${order.orderNumber}_${order.status.name}';
    final riderLine = order.delivery?.riderName != null &&
            order.delivery!.riderName!.trim().isNotEmpty
        ? ' • Rider: ${order.delivery!.riderName}'
        : '';
    final receiptLine = order.mpesaReceipt != null &&
            order.mpesaReceipt!.trim().isNotEmpty
        ? ' • M-Pesa ${order.mpesaReceipt}'
        : '';
    items.add(
      AppNotificationItem(
        id: id,
        category: NotificationCategory.orders,
        title: 'Order #${order.orderNumber} — ${order.status.label}',
        body:
            '${formatKsh(order.total)} • ${order.fulfilmentType == FulfilmentType.counterPickup ? 'Counter Pickup (China Centre)' : 'Bolt Send Delivery'}$riderLine$receiptLine',
        timestamp: order.createdAt,
        route: '/orders',
        isRead: readIds.contains(id),
        ctaLabel: 'Track Order',
      ),
    );
  }

  // 3. Prescription verification updates
  for (final rx in prescriptions) {
    final id = 'rx_${rx.prescriptionNumber}_${rx.status.name}';
    final note = (rx.pharmacistNote ?? '').trim();
    final body = note.isNotEmpty
        ? 'Pharmacist note: $note'
        : switch (rx.status) {
            PrescriptionStatus.pending =>
              'Your prescription is in the pharmacist verification queue (typical review 5–10 mins).',
            PrescriptionStatus.approved =>
              'Approved by Luton Hospital Pharmacist. Ready for checkout or dispensing.',
            PrescriptionStatus.needsClarification =>
              'Our pharmacist needs a quick clarification. Tap to view or contact us on WhatsApp.',
            PrescriptionStatus.rejected =>
              'This prescription could not be verified. Please upload a clearer photo or contact our pharmacist.',
            PrescriptionStatus.dispensed =>
              'Your prescription has been dispensed at Luton Hospital Pharmacy.',
          };
    items.add(
      AppNotificationItem(
        id: id,
        category: NotificationCategory.prescriptions,
        title: 'Prescription #${rx.prescriptionNumber} — ${rx.status.label}',
        body: body,
        timestamp: rx.reviewedAt ?? rx.uploadedAt,
        route: '/upload-rx',
        isRead: readIds.contains(id),
        isUrgent: rx.status == PrescriptionStatus.needsClarification,
        ctaLabel: 'Open Rx',
      ),
    );
  }

  // 4. Live in-stock pharmacy offers
  final offerCount = catalog.offersAndPromotions.length;
  if (offerCount > 0) {
    final id = 'offers_live_$offerCount';
    items.add(
      AppNotificationItem(
        id: id,
        category: NotificationCategory.offers,
        title: '$offerCount Verified Pharmacy Deals Live Today',
        body:
            'Save on in-stock supplements, personal care, and medical devices dispatched from China Centre, Ngong Road.',
        timestamp: catalog.lastSyncedAt ?? DateTime.now(),
        route: '/flash-sales',
        isRead: readIds.contains(id),
        ctaLabel: 'View Offers',
      ),
    );
  }

  // 5. Licensed Pharmacy Welcome & Service Notice
  const welcomeId = 'luton_welcome_v1';
  items.add(
    AppNotificationItem(
      id: welcomeId,
      category: NotificationCategory.account,
      title: 'Welcome to Luton Hospital Pharmacy',
      body:
          'Licensed by PPB (${LutonBrandInfo.licenceNumber}). Fast Bolt Send delivery across Nairobi & Free Counter Pickup at China Centre, Ngong Road.',
      timestamp: DateTime.now().subtract(const Duration(minutes: 5)),
      route: '/home',
      isRead: readIds.contains(welcomeId),
    ),
  );

  items.sort((a, b) {
    if (a.isUrgent != b.isUrgent) return a.isUrgent ? -1 : 1;
    return b.timestamp.compareTo(a.timestamp);
  });
  return items;
});

final unreadNotificationCountProvider = Provider<int>((ref) {
  final items = ref.watch(notificationsListProvider);
  return items.where((item) => !item.isRead).length;
});
