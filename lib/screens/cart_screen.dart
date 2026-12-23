import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/cart_item.dart';
import '../models/delivery_quote.dart';
import '../models/pharmacy_order.dart';
import '../providers/addresses_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/orders_provider.dart';
import '../providers/prescriptions_provider.dart';
import '../widgets/product_card.dart';
import '../widgets/product_image_box.dart';

class CartScreen extends ConsumerStatefulWidget {
  const CartScreen({
    super.key,
    this.isEmbeddedInShell = false,
  });

  final bool isEmbeddedInShell;

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen> {
  final TextEditingController _promoController = TextEditingController();
  DeliveryQuote? _deliveryQuote;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadDeliveryQuote();
    });
  }

  Future<void> _loadDeliveryQuote() async {
    final subtotal = ref.read(cartTotalProvider);
    final address = ref.read(defaultAddressProvider);
    try {
      final quote = await ref.read(ordersProvider.notifier).fetchDeliveryQuote(
            fulfilmentType: FulfilmentType.riderDelivery,
            subtotal: subtotal,
            address: address,
          );
      if (mounted) {
        setState(() => _deliveryQuote = quote);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _deliveryQuote = null);
      }
    }
  }

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

  void _applyPromoCode(String code) {
    final subtotal = ref.read(cartTotalProvider);
    final error =
        ref.read(promoVoucherProvider.notifier).applyCode(code, subtotal);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            error ?? 'Voucher ${code.trim().toUpperCase()} applied!',
          ),
        ),
      );
    if (error == null) {
      _promoController.clear();
    }
  }

  void _openVoucherDrawer() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: LutonColors.cardWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Available Luton Vouchers',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                ...PromoVoucher.availableVouchers.map(
                  (voucher) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: LutonColors.primaryGreenTint,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.local_offer_rounded,
                          color: LutonColors.primaryGreen,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        voucher.code,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        voucher.description,
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: FilledButton(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          _applyPromoCode(voucher.code);
                        },
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 36),
                        ),
                        child: const Text('Apply'),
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
  }

  void _callPharmacist() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Luton Hospital 24/7 Pharmacist Helpline: ${LutonBrandInfo.helpline} • ${LutonBrandInfo.email}',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(cartProvider);
    final otcItems = ref.watch(otcCartItemsProvider);
    final rxItems = ref.watch(rxCartItemsProvider);
    final subtotal = ref.watch(cartTotalProvider);
    final productSavings = ref.watch(cartProductSavingsProvider);
    final promoDiscount = ref.watch(cartPromoDiscountProvider);
    final activeVoucher = ref.watch(promoVoucherProvider);
    final needsRx = ref.watch(needsPrescriptionProvider);
    final prescriptions = ref.watch(prescriptionsProvider);
    final catalog = ref.watch(catalogProvider);

    final usableSavedRx =
        prescriptions.where((rx) => rx.isUsableForCheckout).toList();

    final freeThreshold =
        _deliveryQuote?.freeDeliveryThreshold ?? kFreeDeliveryThresholdKes;
    final remainingForFreeDelivery =
        (freeThreshold - subtotal).clamp(0.0, freeThreshold);
    final deliveryProgress =
        freeThreshold > 0 ? (subtotal / freeThreshold).clamp(0.0, 1.0) : 1.0;
    final estimatedDelivery = _deliveryQuote != null
        ? (subtotal >= freeThreshold ? 0.0 : _deliveryQuote!.deliveryFee)
        : 0.0;
    final grandTotal = (subtotal - promoDiscount).clamp(0.0, double.infinity);

    final inCartIds = {for (final item in items) item.product.id};
    final alsoViewed = catalog.inStockProducts
        .where((p) => !inCartIds.contains(p.id))
        .take(6)
        .toList();
    final quantitiesById = <String, int>{
      for (final item in items) item.product.id: item.quantity,
    };

    return Scaffold(
      backgroundColor: LutonColors.canvasGray,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isEmbeddedInShell,
        backgroundColor: LutonColors.cardWhite,
        foregroundColor: LutonColors.inkPrimary,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: LutonColors.hairline),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Cart (${ref.watch(cartCountProvider)})',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkPrimary,
              ),
            ),
            const Text(
              '100% Genuine • PPB ${LutonBrandInfo.licenceNumber}',
              style: TextStyle(
                fontSize: 10.5,
                color: LutonColors.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          if (items.isNotEmpty)
            TextButton(
              onPressed: () {
                ref.read(cartProvider.notifier).clearCart();
                ref.read(promoVoucherProvider.notifier).clear();
              },
              style: TextButton.styleFrom(
                foregroundColor: LutonColors.accentRed,
              ),
              child: const Text(
                'Clear',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
      body: items.isEmpty
          ? CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                    child: Column(
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          decoration: const BoxDecoration(
                            color: LutonColors.primaryGreenTint,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.shopping_cart_outlined,
                            size: 36,
                            color: LutonColors.primaryGreen,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Your pharmacy cart is empty!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Browse in-stock authentic medicines, vitamins, baby care, or upload a prescription for China Centre pickup or Bolt Send delivery.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: LutonColors.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () {
                            ref.read(activeTabProvider.notifier).select(0);
                            context.go('/home?tab=0');
                          },
                          icon: const Icon(Icons.storefront_rounded, size: 18),
                          label: const Text('Start Shopping'),
                        ),
                      ],
                    ),
                  ),
                ),
                if (alsoViewed.isNotEmpty) ...[
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(14, 8, 14, 10),
                      child: Text(
                        'Customers also viewed',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: LutonColors.inkPrimary,
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                    sliver: SliverGrid(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final p = alsoViewed[index];
                          return ProductCard(
                            product: p,
                            quantityInCart: quantitiesById[p.id] ?? 0,
                            onTap: () => context.push('/product/${p.id}'),
                            onAdd: () =>
                                ref.read(cartProvider.notifier).addItem(p),
                          );
                        },
                        childCount: alsoViewed.length,
                      ),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        mainAxisExtent: ProductCard.uniformHeight,
                      ),
                    ),
                  ),
                ],
              ],
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
              children: [
                // CART SUMMARY Header Banner.
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'CART SUMMARY',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: LutonColors.inkMuted,
                                ),
                              ),
                            ),
                            Text(
                              formatKsh(grandTotal),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: LutonColors.accentRed,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              remainingForFreeDelivery == 0
                                  ? Icons.check_circle_rounded
                                  : Icons.local_shipping_outlined,
                              size: 16,
                              color: LutonColors.primaryGreen,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                remainingForFreeDelivery == 0
                                    ? 'FREE Nairobi rider delivery unlocked!'
                                    : 'Add ${formatKsh(remainingForFreeDelivery)} more for FREE Nairobi delivery',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: LutonColors.inkPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: deliveryProgress,
                            minHeight: 6,
                            backgroundColor: LutonColors.primaryGreenTint,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              LutonColors.primaryGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Rx Attachment Gate Banner.
                if (needsRx) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: LutonColors.rxBadgeBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: LutonColors.rxBadgeBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              color: LutonColors.accentRed,
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Prescription Required Before Checkout',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: LutonColors.accentRed,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Attach a valid doctor\'s script for pharmacist review before placing your Rx order.',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: () => context.push('/upload-rx'),
                              style: FilledButton.styleFrom(
                                backgroundColor: LutonColors.accentRed,
                                minimumSize: const Size(0, 38),
                              ),
                              icon: const Icon(
                                Icons.document_scanner_rounded,
                                size: 16,
                              ),
                              label: const Text('Upload / Select Rx'),
                            ),
                            if (usableSavedRx.isNotEmpty)
                              OutlinedButton.icon(
                                onPressed: () {
                                  ref
                                      .read(cartProvider.notifier)
                                      .attachPrescriptionToPendingRx(
                                        usableSavedRx.first.effectiveFileRef,
                                      );
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Attached ${usableSavedRx.first.prescriptionNumber} to Rx items.',
                                        ),
                                      ),
                                    );
                                },
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 38),
                                ),
                                icon: const Icon(Icons.link_rounded, size: 16),
                                label: Text(
                                  'Use ${usableSavedRx.first.prescriptionNumber}',
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                // Grouped Prescription (Rx) Medicines Section.
                if (rxItems.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _CartSectionHeader(
                    title: 'Prescription (Rx) Medicines',
                    count: rxItems.length,
                    badgeColor: LutonColors.accentRed,
                    badgeBg: LutonColors.rxBadgeBg,
                  ),
                  const SizedBox(height: 8),
                  ...rxItems.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _CartItemCard(
                        item: item,
                        onIncrement: () => ref
                            .read(cartProvider.notifier)
                            .incrementQuantity(item.product.id),
                        onDecrement: () => ref
                            .read(cartProvider.notifier)
                            .decrementQuantity(item.product.id),
                        onRemove: () => ref
                            .read(cartProvider.notifier)
                            .removeItem(item.product.id),
                        onAttachRxTap: () => context.push('/upload-rx'),
                      ),
                    ),
                  ),
                ],

                // Grouped OTC Medicines Section.
                if (otcItems.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _CartSectionHeader(
                    title: 'OTC Medicines & Wellness',
                    count: otcItems.length,
                    badgeColor: LutonColors.primaryGreenDark,
                    badgeBg: LutonColors.otcBadgeBg,
                  ),
                  const SizedBox(height: 8),
                  ...otcItems.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _CartItemCard(
                        item: item,
                        onIncrement: () => ref
                            .read(cartProvider.notifier)
                            .incrementQuantity(item.product.id),
                        onDecrement: () => ref
                            .read(cartProvider.notifier)
                            .decrementQuantity(item.product.id),
                        onRemove: () => ref
                            .read(cartProvider.notifier)
                            .removeItem(item.product.id),
                      ),
                    ),
                  ),
                ],

                // Promo / Voucher Card.
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.confirmation_number_outlined,
                              size: 18,
                              color: LutonColors.primaryGreen,
                            ),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Promo Code / Voucher',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _openVoucherDrawer,
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              child: const Text('View Vouchers'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (activeVoucher != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: LutonColors.primaryGreenTint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.check_circle_rounded,
                                  color: LutonColors.primaryGreen,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${activeVoucher.code} applied (-${formatKsh(promoDiscount)})',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: LutonColors.primaryGreenDark,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => ref
                                      .read(promoVoucherProvider.notifier)
                                      .clear(),
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                          )
                        else
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _promoController,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  decoration: const InputDecoration(
                                    hintText: 'Enter promo code',
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: () =>
                                    _applyPromoCode(_promoController.text),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 42),
                                ),
                                child: const Text('Apply'),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),

                // Totals Breakdown.
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        _SummaryRow(
                          label: 'Subtotal',
                          value: formatKsh(subtotal),
                        ),
                        if (productSavings > 0) ...[
                          const SizedBox(height: 6),
                          _SummaryRow(
                            label: 'Catalog Deal Savings',
                            value: '-${formatKsh(productSavings)}',
                            valueColor: LutonColors.primaryGreen,
                          ),
                        ],
                        if (promoDiscount > 0) ...[
                          const SizedBox(height: 6),
                          _SummaryRow(
                            label: 'Voucher Discount',
                            value: '-${formatKsh(promoDiscount)}',
                            valueColor: LutonColors.primaryGreen,
                          ),
                        ],
                        const SizedBox(height: 6),
                        _SummaryRow(
                          label: 'Bolt Send Delivery (Counter Pickup FREE)',
                          value: estimatedDelivery == 0
                              ? 'FREE'
                              : formatKsh(estimatedDelivery),
                          valueColor: estimatedDelivery == 0
                              ? LutonColors.primaryGreen
                              : LutonColors.inkPrimary,
                        ),
                        const Divider(height: 20),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Estimated Total',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: LutonColors.inkPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              formatKsh(grandTotal),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: LutonColors.accentRed,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // Customers Also Viewed Rail underneath Cart.
                if (alsoViewed.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const Text(
                    'Customers also viewed',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: LutonColors.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: ProductCard.uniformHeight,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: alsoViewed.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final p = alsoViewed[index];
                        return SizedBox(
                          width: 168,
                          child: ProductCard(
                            product: p,
                            quantityInCart: quantitiesById[p.id] ?? 0,
                            onTap: () => context.push('/product/${p.id}'),
                            onAdd: () =>
                                ref.read(cartProvider.notifier).addItem(p),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
      bottomNavigationBar: items.isEmpty
          ? null
          : Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              decoration: const BoxDecoration(
                color: LutonColors.cardWhite,
                border: Border(top: BorderSide(color: LutonColors.hairline)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    // Call Pharmacist square button.
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: OutlinedButton(
                        onPressed: _callPharmacist,
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Icon(Icons.call_outlined, size: 22),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: FilledButton.icon(
                          onPressed: () {
                            if (needsRx) {
                              context.push('/upload-rx');
                            } else {
                              context.push('/checkout');
                            }
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: needsRx
                                ? LutonColors.accentRed
                                : LutonColors.primaryGreen,
                          ),
                          icon: Icon(
                            needsRx
                                ? Icons.document_scanner_rounded
                                : Icons.lock_outline_rounded,
                            size: 18,
                          ),
                          label: Text(
                            needsRx
                                ? 'Upload Rx to Continue'
                                : 'Checkout (${formatKsh(grandTotal)})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _CartSectionHeader extends StatelessWidget {
  const _CartSectionHeader({
    required this.title,
    required this.count,
    required this.badgeColor,
    required this.badgeBg,
  });

  final String title;
  final int count;
  final Color badgeColor;
  final Color badgeBg;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: LutonColors.inkPrimary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: badgeBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: badgeColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({
    required this.item,
    required this.onIncrement,
    required this.onDecrement,
    required this.onRemove,
    this.onAttachRxTap,
  });

  final CartItem item;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onRemove;
  final VoidCallback? onAttachRxTap;

  @override
  Widget build(BuildContext context) {
    final subtitleParts = <String>[
      item.product.displayBrand,
      if (item.selectedVariation != null &&
          item.selectedVariation!.trim().isNotEmpty)
        item.selectedVariation!
      else if (item.product.displayPackSize.isNotEmpty)
        item.product.displayPackSize,
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LutonProductImage(
                  url: item.product.imageUrl,
                  category: item.product.category,
                  width: 64,
                  height: 64,
                  padding: const EdgeInsets.all(6),
                  borderRadius: BorderRadius.circular(9),
                  iconSize: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: LutonColors.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitleParts.join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: LutonColors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            formatKsh(item.lineTotal),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: LutonColors.accentRed,
                            ),
                          ),
                          if (item.product.hasDiscount) ...[
                            Text(
                              formatKsh(item.product.price * item.quantity),
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: LutonColors.inkMuted,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: LutonColors.accentRedTint,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '-${item.product.discountPercent}%',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: LutonColors.accentRed,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          StockStatusBadge(product: item.product, compact: true),
                          const Text(
                            'LUTON EXPRESS',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: LutonColors.primaryGreen,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 16),
            Row(
              children: [
                TextButton.icon(
                  onPressed: onRemove,
                  style: TextButton.styleFrom(
                    foregroundColor: LutonColors.accentRed,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 17),
                  label: const Text(
                    'Remove',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 6),
                if (item.product.requiresPrescription)
                  Flexible(
                    child: item.hasPrescription
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: LutonColors.otcBadgeBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'Rx Attached',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: LutonColors.primaryGreenDark,
                              ),
                            ),
                          )
                        : InkWell(
                            onTap: onAttachRxTap,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: LutonColors.rxBadgeBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: LutonColors.rxBadgeBorder,
                                ),
                              ),
                              child: const Text(
                                'Attach Rx',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: LutonColors.accentRed,
                                ),
                              ),
                            ),
                          ),
                  ),
                const Spacer(),
                Container(
                  decoration: BoxDecoration(
                    color: LutonColors.canvasGray,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: LutonColors.hairline),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: onDecrement,
                        icon: const Icon(Icons.remove_rounded, size: 17),
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 30,
                        ),
                        padding: EdgeInsets.zero,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          '${item.quantity}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: onIncrement,
                        icon: const Icon(
                          Icons.add_rounded,
                          size: 17,
                          color: LutonColors.primaryGreen,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 30,
                        ),
                        padding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueColor = LutonColors.inkPrimary,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              color: LutonColors.inkSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
