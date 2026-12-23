import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/pharmacy_order.dart';
import '../providers/cart_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/orders_provider.dart';
import '../widgets/luton_assistant_sheet.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({
    super.key,
    this.initialStatusTab,
  });

  final String? initialStatusTab;

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  static const List<(String, String)> _tabs = [
    ('all', 'All'),
    ('pending_rx', 'Pending Rx'),
    ('preparing', 'Preparing'),
    ('dispatched', 'Dispatched'),
    ('delivered', 'Delivered'),
    ('returns', 'Returns'),
  ];

  late String _activeTab;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialStatusTab?.trim().toLowerCase();
    _activeTab = _tabs.any((t) => t.$1 == initial) ? initial! : 'all';
  }

  List<PharmacyOrder> _filterOrders(List<PharmacyOrder> orders) {
    return switch (_activeTab) {
      'pending_rx' => orders
          .where((o) => o.status == OrderStatus.pendingRxReview)
          .toList(),
      'preparing' => orders
          .where((o) =>
              o.status == OrderStatus.confirmed ||
              o.status == OrderStatus.packing ||
              o.status == OrderStatus.readyForPickup)
          .toList(),
      'dispatched' => orders
          .where((o) => o.status == OrderStatus.outForDelivery)
          .toList(),
      'delivered' =>
        orders.where((o) => o.status == OrderStatus.completed).toList(),
      'returns' =>
        orders.where((o) => o.status == OrderStatus.cancelled).toList(),
      _ => orders,
    };
  }

  void _openOrderDetails(PharmacyOrder order) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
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
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Order ${order.orderNumber}',
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: LutonColors.inkPrimary,
                            ),
                          ),
                          Text(
                            DateFormat('dd MMM yyyy • HH:mm')
                                .format(order.createdAt),
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: LutonColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (order.status != OrderStatus.cancelled) ...[
                  _OrderProgressTracker(status: order.status),
                  const SizedBox(height: 14),
                ],
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: LutonColors.hairline),
                  ),
                  child: Column(
                    children: [
                      _ConfirmRow('Order Status', order.status.label),
                      const SizedBox(height: 6),
                      _ConfirmRow(
                        'Payment Status',
                        order.paymentStatus.toUpperCase(),
                      ),
                      if (order.mpesaReceiptNumber != null) ...[
                        const SizedBox(height: 6),
                        _ConfirmRow(
                          'M-Pesa Receipt',
                          order.mpesaReceiptNumber!,
                        ),
                      ],
                      if (order.delivery != null) ...[
                        const SizedBox(height: 6),
                        _ConfirmRow(
                          'Bolt / Dispatch',
                          '${order.delivery!.riderName ?? 'Luton Dispatch'} (${order.delivery!.status.replaceAll('_', ' ')})',
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Items Ordered',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: LutonColors.inkPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                ...order.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${item.quantity}x ${item.product.name}',
                            style: const TextStyle(
                              fontSize: 12.8,
                              color: LutonColors.inkPrimary,
                            ),
                          ),
                        ),
                        Text(
                          formatKsh(item.lineTotal),
                          style: const TextStyle(
                            fontSize: 12.8,
                            fontWeight: FontWeight.w700,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 22),
                _ConfirmRow('Subtotal', formatKsh(order.subtotal)),
                const SizedBox(height: 5),
                _ConfirmRow(
                  'Delivery Fee',
                  order.deliveryFee == 0 ? 'FREE' : formatKsh(order.deliveryFee),
                ),
                const SizedBox(height: 7),
                _ConfirmRow('Total', formatKsh(order.total), boldValue: true),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allOrders = ref.watch(ordersProvider);
    final incompleteOrders = ref.watch(incompleteOrdersProvider);
    final orders = _filterOrders(allOrders);
    final cartCount = ref.watch(cartCountProvider);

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
              'My Orders & Tracking',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkPrimary,
              ),
            ),
            Text(
              'Pharmacist review, Bolt Send & counter pickup',
              style: TextStyle(
                fontSize: 11,
                color: LutonColors.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => LutonAssistantSheet.show(context),
            tooltip: 'Order Help',
            icon: const Icon(
              Icons.support_agent_outlined,
              size: 22,
              color: LutonColors.inkPrimary,
            ),
          ),
          IconButton(
            onPressed: () => context.push('/cart'),
            tooltip: 'Open Cart',
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(
                  Icons.shopping_bag_outlined,
                  size: 22,
                  color: LutonColors.inkPrimary,
                ),
                if (cartCount > 0)
                  Positioned(
                    right: -5,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      constraints: const BoxConstraints(minWidth: 16),
                      decoration: BoxDecoration(
                        color: LutonColors.accentRed,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$cartCount',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Clean pill status filter bar (crisp slate active state, white background)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: _tabs.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final tab = _tabs[index];
                  final selected = tab.$1 == _activeTab;
                  return InkWell(
                    onTap: () => setState(() => _activeTab = tab.$1),
                    borderRadius: BorderRadius.circular(20),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? LutonColors.inkPrimary
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        tab.$2,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? Colors.white
                              : LutonColors.inkSecondary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const Divider(height: 1, color: LutonColors.hairline),
          if (incompleteOrders.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.pending_actions_rounded,
                    color: Color(0xFFB45309),
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Unpaid order: ${incompleteOrders.first.orderNumber}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF92400E),
                          ),
                        ),
                        Text(
                          '${formatKsh(incompleteOrders.first.total)} • Payment not completed',
                          style: const TextStyle(
                            fontSize: 11.2,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    onPressed: () =>
                        context.push(cartCount > 0 ? '/checkout' : '/cart'),
                    style: FilledButton.styleFrom(
                      backgroundColor: LutonColors.primaryGreen,
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: const Text(
                      'Pay Now',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              color: LutonColors.inkPrimary,
              onRefresh: () =>
                  ref.read(ordersProvider.notifier).refreshOrders(),
              child: orders.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(28),
                      children: [
                        const SizedBox(height: 32),
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: LutonColors.hairline),
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Icon(
                                  Icons.receipt_long_outlined,
                                  size: 28,
                                  color: LutonColors.inkSecondary,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                _activeTab == 'all'
                                    ? 'No pharmacy orders yet'
                                    : 'No orders in ${_tabs.firstWhere((t) => t.$1 == _activeTab).$2}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: LutonColors.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Once you place an order, track M-Pesa confirmation, pharmacist dispensing, and Bolt Send riders right here.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.45,
                                  color: LutonColors.inkSecondary,
                                ),
                              ),
                              const SizedBox(height: 18),
                              SizedBox(
                                width: double.infinity,
                                height: 44,
                                child: FilledButton(
                                  onPressed: () {
                                    ref.read(activeTabProvider.notifier).select(0);
                                    context.go('/home?tab=0');
                                  },
                                  child: const Text('Browse Medicines'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                      itemCount: orders.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final order = orders[index];
                        return _OrderTrackingCard(
                          order: order,
                          onViewDetails: () => _openOrderDetails(order),
                          onReorder: () {
                            final cartNotifier =
                                ref.read(cartProvider.notifier);
                            for (final item in order.items) {
                              cartNotifier.addItem(
                                item.product,
                                quantity: item.quantity,
                                selectedVariation: item.selectedVariation,
                              );
                            }
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Added ${order.items.length} item(s) to cart.',
                                  ),
                                  action: SnackBarAction(
                                    label: 'View Cart',
                                    textColor: const Color(0xFF86EFAC),
                                    onPressed: () => context.push('/cart'),
                                  ),
                                ),
                              );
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

class _OrderTrackingCard extends StatelessWidget {
  const _OrderTrackingCard({
    required this.order,
    required this.onViewDetails,
    required this.onReorder,
  });

  final PharmacyOrder order;
  final VoidCallback onViewDetails;
  final VoidCallback onReorder;

  @override
  Widget build(BuildContext context) {
    final (statusBg, statusFg) = switch (order.status) {
      OrderStatus.pendingRxReview => (
          const Color(0xFFFEF3C7),
          const Color(0xFFB45309),
        ),
      OrderStatus.confirmed ||
      OrderStatus.packing ||
      OrderStatus.readyForPickup ||
      OrderStatus.outForDelivery =>
        (LutonColors.primaryGreenTint, LutonColors.primaryGreenDark),
      OrderStatus.completed => (
          const Color(0xFFEFF6FF),
          const Color(0xFF1D4ED8),
        ),
      OrderStatus.cancelled => (
          const Color(0xFFFEF2F2),
          LutonColors.accentRed,
        ),
    };

    final formattedDate =
        DateFormat('dd MMM yyyy • HH:mm').format(order.createdAt);

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LutonColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.orderNumber,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.2,
                        fontWeight: FontWeight.w800,
                        color: LutonColors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$formattedDate • ${order.totalUnits} unit(s)',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: LutonColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  order.status.label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: statusFg,
                  ),
                ),
              ),
            ],
          ),
          if (order.status != OrderStatus.cancelled) ...[
            const SizedBox(height: 12),
            _OrderProgressTracker(status: order.status),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _OrderMetaChip(
                icon: Icons.payments_outlined,
                label: 'Payment: ${order.paymentStatus.toUpperCase()}',
              ),
              if (order.mpesaReceiptNumber != null)
                _OrderMetaChip(
                  icon: Icons.verified_outlined,
                  label: 'M-Pesa: ${order.mpesaReceiptNumber}',
                ),
              _OrderMetaChip(
                icon: order.fulfilmentType == FulfilmentType.counterPickup
                    ? Icons.storefront_outlined
                    : Icons.delivery_dining_outlined,
                label: order.fulfilmentType == FulfilmentType.counterPickup
                    ? 'Counter Pickup'
                    : (order.delivery?.riderName != null
                        ? 'Rider: ${order.delivery!.riderName}'
                        : 'Bolt Send Delivery'),
              ),
            ],
          ),
          if (order.delivery?.trackingNumber != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: LutonColors.hairline),
              ),
              child: Text(
                'Dispatch Ref: ${order.delivery!.trackingNumber} • ${order.delivery!.status.replaceAll('_', ' ').toUpperCase()}',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: LutonColors.inkSecondary,
                ),
              ),
            ),
          ],
          const Divider(height: 20, color: LutonColors.hairline),
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Order Total',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: LutonColors.inkMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    formatKsh(order.total),
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w900,
                      color: LutonColors.accentRed,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              OutlinedButton(
                onPressed: onViewDetails,
                style: OutlinedButton.styleFrom(
                  foregroundColor: LutonColors.inkPrimary,
                  side: const BorderSide(color: LutonColors.hairline),
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: const Text(
                  'Track Details',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: onReorder,
                style: FilledButton.styleFrom(
                  backgroundColor: LutonColors.primaryGreen,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.replay_rounded, size: 15),
                label: const Text(
                  'Reorder',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OrderMetaChip extends StatelessWidget {
  const _OrderMetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LutonColors.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: LutonColors.inkSecondary),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: LutonColors.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class OrderConfirmationScreen extends ConsumerWidget {
  const OrderConfirmationScreen({
    super.key,
    required this.orderId,
  });

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(ordersProvider.notifier).findById(orderId);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.white,
        foregroundColor: LutonColors.inkPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: LutonColors.hairline),
        ),
        title: const Text(
          'Order Confirmed',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: LutonColors.inkPrimary,
          ),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: LutonColors.hairline),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: const BoxDecoration(
                    color: LutonColors.primaryGreenTint,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle_rounded,
                    size: 40,
                    color: LutonColors.primaryGreen,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Thank You! Order Received',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: LutonColors.inkPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Order Reference: $orderId',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: LutonColors.primaryGreenDark,
                  ),
                ),
                if (order != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: LutonColors.hairline),
                    ),
                    child: Column(
                      children: [
                        _ConfirmRow('Status', order.status.label),
                        const SizedBox(height: 6),
                        _ConfirmRow(
                          'Fulfilment',
                          order.fulfilmentType == FulfilmentType.counterPickup
                              ? 'Luton Counter Pickup (Ngong Road)'
                              : (order.deliveryAddress?.label ??
                                  'Bolt Send Delivery'),
                        ),
                        if (order.mpesaReceiptNumber != null) ...[
                          const SizedBox(height: 6),
                          _ConfirmRow(
                            'M-Pesa Receipt',
                            order.mpesaReceiptNumber!,
                          ),
                        ],
                        const SizedBox(height: 6),
                        _ConfirmRow(
                          'Total',
                          formatKsh(order.total),
                          boldValue: true,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton(
                    onPressed: () => context.go('/orders'),
                    child: const Text('Track in My Orders'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton(
                    onPressed: () {
                      ref.read(activeTabProvider.notifier).select(0);
                      context.go('/home?tab=0');
                    },
                    child: const Text('Continue Shopping'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderProgressTracker extends StatelessWidget {
  const _OrderProgressTracker({required this.status});

  final OrderStatus status;

  int get _activeStep => switch (status) {
        OrderStatus.pendingRxReview => 0,
        OrderStatus.confirmed || OrderStatus.packing => 1,
        OrderStatus.readyForPickup || OrderStatus.outForDelivery => 2,
        OrderStatus.completed => 3,
        OrderStatus.cancelled => 0,
      };

  @override
  Widget build(BuildContext context) {
    const labels = ['Placed', 'Verified', 'Dispatched', 'Delivered'];
    final current = _activeStep;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: LutonColors.hairline),
      ),
      child: Row(
        children: List.generate(labels.length * 2 - 1, (i) {
          if (i.isOdd) {
            final stepIndex = i ~/ 2;
            final completed = stepIndex < current;
            return Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.only(bottom: 14),
                color: completed
                    ? LutonColors.primaryGreen
                    : LutonColors.hairline,
              ),
            );
          }
          final stepIndex = i ~/ 2;
          final reached = stepIndex <= current;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 19,
                height: 19,
                decoration: BoxDecoration(
                  color: reached ? LutonColors.primaryGreen : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: reached
                        ? LutonColors.primaryGreen
                        : const Color(0xFFCBD5E1),
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  reached ? Icons.check_rounded : Icons.circle,
                  size: reached ? 11 : 5,
                  color: reached ? Colors.white : LutonColors.inkMuted,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                labels[stepIndex],
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: reached ? FontWeight.w800 : FontWeight.w600,
                  color: reached ? LutonColors.inkPrimary : LutonColors.inkMuted,
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _ConfirmRow extends StatelessWidget {
  const _ConfirmRow(this.label, this.value, {this.boldValue = false});

  final String label;
  final String value;
  final bool boldValue;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            color: LutonColors.inkMuted,
          ),
        ),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: boldValue ? 14 : 12.5,
              fontWeight: boldValue ? FontWeight.w900 : FontWeight.w700,
              color: boldValue ? LutonColors.accentRed : LutonColors.inkPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
