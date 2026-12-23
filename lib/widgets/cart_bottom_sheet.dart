import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../providers/cart_provider.dart';

class CartBottomSheet extends ConsumerWidget {
  const CartBottomSheet({
    super.key,
    required this.onUploadRxTap,
  });

  final VoidCallback onUploadRxTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(cartProvider);
    final total = ref.watch(cartTotalProvider);
    final needsRx = ref.watch(needsPrescriptionProvider);
    final notifier = ref.read(cartProvider.notifier);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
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
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text(
                  'Your Pharmacy Cart',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: LutonColors.textPrimary,
                  ),
                ),
                const Spacer(),
                if (items.isNotEmpty)
                  TextButton(
                    onPressed: notifier.clearCart,
                    style: TextButton.styleFrom(
                      foregroundColor: LutonColors.accentRed,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Clear'),
                  ),
              ],
            ),
            if (needsRx) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: LutonColors.rxBadgeBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: LutonColors.rxBadgeBorder),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: LutonColors.accentRed,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Prescription required for Rx items before checkout.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: LutonColors.accentRed,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        onUploadRxTap();
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: LutonColors.accentRed,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Upload Rx'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.shopping_cart_outlined,
                        size: 40,
                        color: LutonColors.textMuted,
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Your cart is empty',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: LutonColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 12),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      item.product.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  if (item.product.requiresPrescription) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: LutonColors.rxBadgeBg,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: LutonColors.rxBadgeBorder,
                                        ),
                                      ),
                                      child: const Text(
                                        'Rx',
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                          color: LutonColors.accentRed,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                CurrencyFormatter.kes(item.lineTotal),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: LutonColors.accentRed,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: () =>
                                  notifier.decrementQuantity(item.product.id),
                              icon: const Icon(Icons.remove_circle_outline),
                              iconSize: 20,
                              color: LutonColors.textSecondary,
                              visualDensity: VisualDensity.compact,
                            ),
                            Text(
                              '${item.quantity}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            IconButton(
                              onPressed: () =>
                                  notifier.incrementQuantity(item.product.id),
                              icon: const Icon(Icons.add_circle_outline),
                              iconSize: 20,
                              color: LutonColors.primaryGreen,
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Text(
                    'Subtotal',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: LutonColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    CurrencyFormatter.kes(total),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: LutonColors.accentRed,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: FilledButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    if (needsRx) {
                      onUploadRxTap();
                    }
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: needsRx
                        ? LutonColors.accentRed
                        : LutonColors.primaryGreen,
                  ),
                  child: Text(
                    needsRx
                        ? 'Upload Rx to Continue'
                        : 'Proceed to Checkout',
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
