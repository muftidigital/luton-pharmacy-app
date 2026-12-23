import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/product.dart';
import 'product_image_box.dart';

class VariantPickerSelection {
  const VariantPickerSelection({
    required this.quantity,
    required this.variation,
    required this.fulfillmentMode,
  });

  final int quantity;
  final String variation;
  final String fulfillmentMode; // 'pickup' | 'delivery'
}

/// Slide-up Variant, Quantity & Fulfillment Picker Sheet (Section 13).
class VariantPickerSheet extends StatefulWidget {
  const VariantPickerSheet({
    super.key,
    required this.product,
    this.initialQuantity = 1,
    this.initialVariation,
    this.initialFulfillmentMode = 'pickup',
  });

  final Product product;
  final int initialQuantity;
  final String? initialVariation;
  final String initialFulfillmentMode;

  static Future<VariantPickerSelection?> show(
    BuildContext context, {
    required Product product,
    int initialQuantity = 1,
    String? initialVariation,
    String initialFulfillmentMode = 'pickup',
  }) {
    return showModalBottomSheet<VariantPickerSelection>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LutonColors.cardWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => VariantPickerSheet(
        product: product,
        initialQuantity: initialQuantity,
        initialVariation: initialVariation,
        initialFulfillmentMode: initialFulfillmentMode,
      ),
    );
  }

  @override
  State<VariantPickerSheet> createState() => _VariantPickerSheetState();
}

class _VariantPickerSheetState extends State<VariantPickerSheet> {
  late int _quantity;
  late String _selectedVariation;
  late String _fulfillmentMode;

  @override
  void initState() {
    super.initState();
    final maxStock = widget.product.stockQuantity > 0
        ? widget.product.stockQuantity
        : 1;
    _quantity = widget.initialQuantity.clamp(1, maxStock);
    final options = widget.product.effectiveVariations;
    _selectedVariation = widget.initialVariation ?? options.first;
    _fulfillmentMode = widget.initialFulfillmentMode;
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final variations = product.effectiveVariations;
    final maxStock = product.stockQuantity > 0 ? product.stockQuantity : 1;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: LutonColors.hairline,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LutonProductImage(
                  url: product.imageUrl,
                  category: product.category,
                  width: 78,
                  height: 78,
                  padding: const EdgeInsets.all(6),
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
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: LutonColors.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            formatKsh(product.effectivePrice * _quantity),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: LutonColors.accentRed,
                            ),
                          ),
                          if (product.hasDiscount) ...[
                            const SizedBox(width: 6),
                            Text(
                              formatKsh(product.price * _quantity),
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: LutonColors.inkMuted,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      StockStatusBadge(product: product, compact: true),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 20),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const Divider(height: 22),

            // Pack Size / Strength Variation Chips.
            const Text(
              'Pack Size / Option',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: variations.map((option) {
                final selected = option == _selectedVariation;
                return ChoiceChip(
                  label: Text(option),
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) =>
                      setState(() => _selectedVariation = option),
                  selectedColor: LutonColors.primaryGreenTint,
                  side: BorderSide(
                    color: selected
                        ? LutonColors.primaryGreen
                        : LutonColors.hairline,
                    width: selected ? 1.4 : 1,
                  ),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? LutonColors.primaryGreenDark
                        : LutonColors.inkPrimary,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // Fulfillment Toggle (Counter Pickup vs. Rider Delivery).
            const Text(
              'Fulfillment Method',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _ModeToggleChip(
                    icon: Icons.storefront_rounded,
                    label: 'Counter Pickup (FREE)',
                    selected: _fulfillmentMode == 'pickup',
                    onTap: () => setState(() => _fulfillmentMode = 'pickup'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ModeToggleChip(
                    icon: Icons.two_wheeler_rounded,
                    label: 'Rider Delivery',
                    selected: _fulfillmentMode == 'delivery',
                    onTap: () => setState(() => _fulfillmentMode = 'delivery'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Quantity Stepper Row (clamped to stock_quantity).
            Row(
              children: [
                const Text(
                  'Quantity',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: LutonColors.inkPrimary,
                  ),
                ),
                const Spacer(),
                Container(
                  decoration: BoxDecoration(
                    color: LutonColors.canvasGray,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: LutonColors.hairline),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: _quantity > 1
                            ? () => setState(() => _quantity -= 1)
                            : null,
                        icon: const Icon(Icons.remove_rounded, size: 18),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          '$_quantity',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _quantity < maxStock
                            ? () => setState(() => _quantity += 1)
                            : null,
                        icon: const Icon(
                          Icons.add_rounded,
                          size: 18,
                          color: LutonColors.primaryGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Full-width OK / Confirm Primary Button.
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: () {
                  Navigator.of(context).pop(
                    VariantPickerSelection(
                      quantity: _quantity,
                      variation: _selectedVariation,
                      fulfillmentMode: _fulfillmentMode,
                    ),
                  );
                },
                child: Text(
                  'Confirm • ${formatKsh(product.effectivePrice * _quantity)}',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeToggleChip extends StatelessWidget {
  const _ModeToggleChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? LutonColors.primaryGreenTint : LutonColors.canvasGray,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? LutonColors.primaryGreen : LutonColors.hairline,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected
                  ? LutonColors.primaryGreenDark
                  : LutonColors.inkSecondary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? LutonColors.primaryGreenDark
                      : LutonColors.inkPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
