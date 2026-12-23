import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../widgets/product_image_box.dart';
import '../widgets/variant_picker_sheet.dart';

class _FlashSlot {
  const _FlashSlot({
    required this.time,
    required this.status,
    required this.isActive,
  });

  final String time;
  final String status;
  final bool isActive;
}

class FlashSalesScreen extends ConsumerStatefulWidget {
  const FlashSalesScreen({super.key});

  @override
  ConsumerState<FlashSalesScreen> createState() => _FlashSalesScreenState();
}

class _FlashSalesScreenState extends ConsumerState<FlashSalesScreen> {
  static const List<_FlashSlot> _slots = [
    _FlashSlot(time: '08:00', status: 'Over', isActive: false),
    _FlashSlot(time: '10:00', status: 'Over', isActive: false),
    _FlashSlot(time: '12:00', status: 'On Going', isActive: true),
    _FlashSlot(time: '14:00', status: 'Coming Up', isActive: false),
  ];

  int _selectedSlotIndex = 2;
  String _selectedCategory = 'All';
  Duration _remaining = const Duration(hours: 1, minutes: 12, seconds: 37);
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remaining.inSeconds > 0) {
        setState(() => _remaining -= const Duration(seconds: 1));
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  String _twoDigits(int n) => n.toString().padLeft(2, '0');

  Future<void> _grabDeal(Product product) async {
    if (!product.isInStock) return;
    final selection = await VariantPickerSheet.show(context, product: product);
    if (selection == null || !mounted) return;
    ref.read(cartProvider.notifier).addItem(
          product,
          quantity: selection.quantity,
          selectedVariation: selection.variation,
          fulfillmentMode: selection.fulfillmentMode,
        );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Grabbed ${selection.quantity}x ${product.name}!'),
          action: SnackBarAction(
            label: 'Cart',
            textColor: const Color(0xFF86EFAC),
            onPressed: () => context.push('/cart'),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final categories = catalog.departmentNames;
    final deals = catalog.offersAndPromotions.where((p) {
      if (_selectedCategory == 'All') return true;
      if (_selectedCategory == 'Rx Essentials') return p.requiresPrescription;
      return p.category.toLowerCase() == _selectedCategory.toLowerCase();
    }).toList();

    final hours = _twoDigits(_remaining.inHours);
    final minutes = _twoDigits(_remaining.inMinutes.remainder(60));
    final seconds = _twoDigits(_remaining.inSeconds.remainder(60));

    return Scaffold(
      backgroundColor: LutonColors.canvasGray,
      body: CustomScrollView(
        slivers: [
          // Urgency Gradient Header + Hourly Slot Tabs (crimson to deep emerald).
          SliverToBoxAdapter(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF991B1B),
                    LutonColors.accentRed,
                    LutonColors.emeraldDeep,
                  ],
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/home');
                            }
                          },
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                          ),
                        ),
                        const Icon(
                          Icons.flash_on_rounded,
                          color: Color(0xFFFDE047),
                          size: 22,
                        ),
                        const SizedBox(width: 4),
                        const Expanded(
                          child: Text(
                            'Luton Flash Sales',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => context.push('/cart'),
                          icon: const Icon(
                            Icons.shopping_cart_outlined,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    // Hourly slot tabs.
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                      child: Row(
                        children: List.generate(_slots.length, (index) {
                          final slot = _slots[index];
                          final selected = index == _selectedSlotIndex;
                          return Expanded(
                            child: GestureDetector(
                              onTap: () =>
                                  setState(() => _selectedSlotIndex = index),
                              child: Container(
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 7),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      slot.time,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: selected
                                            ? LutonColors.flashOrangeRed
                                            : Colors.white,
                                      ),
                                    ),
                                    Text(
                                      slot.status,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? LutonColors.inkPrimary
                                            : Colors.white
                                                .withValues(alpha: 0.85),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Live Countdown Strip.
          SliverToBoxAdapter(
            child: Container(
              color: LutonColors.cardWhite,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'DAILY HEALTH DEALS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: LutonColors.flashOrangeRed,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Ends in ',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: LutonColors.inkSecondary,
                    ),
                  ),
                  _TimerDigitBox(hours),
                  const Text(' : ', style: TextStyle(fontWeight: FontWeight.w800)),
                  _TimerDigitBox(minutes),
                  const Text(' : ', style: TextStyle(fontWeight: FontWeight.w800)),
                  _TimerDigitBox(seconds),
                ],
              ),
            ),
          ),

          // Category Filter Chips.
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: SizedBox(
                height: 34,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (context, index) {
                    final cat = categories[index];
                    final selected = cat == _selectedCategory;
                    return ChoiceChip(
                      label: Text(cat),
                      selected: selected,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                      visualDensity: VisualDensity.compact,
                    );
                  },
                ),
              ),
            ),
          ),

          // Horizontal Deal Rows.
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
            sliver: SliverList.separated(
              itemCount: deals.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final product = deals[index];
                final percentLeft = ((product.stockQty / 100.0).clamp(0.1, 0.9));
                final isComingUp = _selectedSlotIndex == 3;
                final isOver = _selectedSlotIndex < 2;

                return Card(
                  child: InkWell(
                    onTap: () => context.push('/product/${product.id}'),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        children: [
                          LutonProductImage(
                            url: product.imageUrl,
                            category: product.category,
                            width: 96,
                            height: 96,
                            padding: const EdgeInsets.all(8),
                            badgeText: product.hasDiscount
                                ? '-${product.discountPercent}%'
                                : null,
                            badgeColor: LutonColors.accentRed,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  product.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    height: 1.25,
                                    fontWeight: FontWeight.w700,
                                    color: LutonColors.inkPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Text(
                                      formatKsh(product.effectivePrice),
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w900,
                                        color: LutonColors.accentRed,
                                      ),
                                    ),
                                    if (product.hasDiscount) ...[
                                      const SizedBox(width: 6),
                                      Text(
                                        formatKsh(product.price),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: LutonColors.inkMuted,
                                          decoration:
                                              TextDecoration.lineThrough,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            child: LinearProgressIndicator(
                                              value: percentLeft,
                                              minHeight: 7,
                                              backgroundColor:
                                                  LutonColors.accentRedTint,
                                              valueColor:
                                                  AlwaysStoppedAnimation<Color>(
                                                product.isLowStock
                                                    ? LutonColors.flashOrangeRed
                                                    : LutonColors.primaryGreen,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            product.isLowStock
                                                ? 'Low Stock (${product.stockQty} left)'
                                                : '${(percentLeft * 100).round()}% Left • ${product.stockQty} units',
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              color: LutonColors.inkSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    SizedBox(
                                      height: 34,
                                      child: FilledButton(
                                        onPressed: (!product.isInStock || isOver)
                                            ? null
                                            : () => _grabDeal(product),
                                        style: FilledButton.styleFrom(
                                          backgroundColor: isComingUp
                                              ? LutonColors.primaryGreen
                                              : LutonColors.flashOrangeRed,
                                          minimumSize: const Size(0, 34),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                        ),
                                        child: Text(
                                          !product.isInStock
                                              ? 'Sold Out'
                                              : (isOver
                                                  ? 'Ended'
                                                  : (isComingUp
                                                      ? 'Remind'
                                                      : 'Grab It')),
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TimerDigitBox extends StatelessWidget {
  const _TimerDigitBox(this.value);

  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: LutonColors.inkPrimary,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        value,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
