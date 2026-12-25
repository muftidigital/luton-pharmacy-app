import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import 'product_image_box.dart';

/// World-class Luton Hospital Pharmacy product card combining the live web
/// storefront's clean clinical hierarchy (Genuine + In Stock trust row, bold
/// crimson KES pricing, dual solid Green `Shop` + Red `View` CTAs) with
/// Amazon/Alibaba-grade polish (crisp hairline framing, wishlist heart,
/// star rating, discount pill, and Rx badge).
class ProductCard extends ConsumerWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.onAdd,
    this.quantityInCart = 0,
    this.onTap,
  });

  final Product product;
  final VoidCallback onAdd;
  final int quantityInCart;
  final VoidCallback? onTap;

  /// Uniform card height across grids and horizontal carousels.
  static const double uniformHeight = 294.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isWishlisted = ref.watch(
      wishlistProvider.select((ids) => ids.contains(product.id)),
    );

    final eyebrow = product.category.trim().isNotEmpty &&
            product.category.trim().toLowerCase() != 'general'
        ? product.category.trim()
        : product.displayBrand;

    return RepaintBoundary(
      child: Container(
        decoration: BoxDecoration(
          color: LutonColors.cardWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: LutonColors.hairline,
            width: 1,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A0F172A),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Clean high-contrast clinical image stage (#F8FAF9, BoxFit.contain).
                SizedBox(
                  height: 118,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ProductImageBox(
                        imageUrl: product.imageUrl,
                        category: product.category,
                        height: 118,
                        padding: const EdgeInsets.all(8),
                        borderRadius: BorderRadius.circular(9),
                        iconSize: 24,
                      ),
                      // Top-left: Show bold Rx badge only for prescription items so OTC stays clean.
                      if (product.requiresPrescription)
                        Positioned(
                          top: 6,
                          left: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: LutonColors.accentRed,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Text(
                              'Rx',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ),
                      // Top-right: Crimson "-XX%" discount pill when on sale.
                      if (product.hasDiscount)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: LutonColors.accentRed,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              '-${product.discountPercent}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      // Bottom-right: Subtle Wishlist Heart toggle.
                      Positioned(
                        bottom: 5,
                        right: 5,
                        child: Material(
                          color: Colors.white.withValues(alpha: 0.94),
                          shape: const CircleBorder(),
                          elevation: 1,
                          shadowColor: Colors.black.withValues(alpha: 0.14),
                          child: InkWell(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              ref
                                  .read(wishlistProvider.notifier)
                                  .toggle(product.id);
                            },
                            customBorder: const CircleBorder(),
                            child: Padding(
                              padding: const EdgeInsets.all(5),
                              child: Icon(
                                isWishlisted
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                size: 14.5,
                                color: isWishlisted
                                    ? LutonColors.accentRed
                                    : LutonColors.inkMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // 2. Subtle Category / Brand Eyebrow + Star Rating.
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        eyebrow,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          color: LutonColors.inkMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.star_rounded,
                      size: 12.5,
                      color: LutonColors.amberRating,
                    ),
                    const SizedBox(width: 1),
                    Text(
                      product.rating.toStringAsFixed(1),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: LutonColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2.5),

                // 3. Product Name (Crisp 2-line bold title).
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.3,
                    height: 1.22,
                    fontWeight: FontWeight.w700,
                    color: LutonColors.inkPrimary,
                  ),
                ),
                const SizedBox(height: 6),

                // 4. Signature Luton Website Trust Micro-Row ("Genuine" + "In Stock").
                Row(
                  children: [
                    const _TrustMicroChip(
                      icon: Icons.verified_user_outlined,
                      label: 'Genuine',
                      fg: LutonColors.primaryGreenDark,
                      bg: Color(0xFFECFDF5),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: _TrustMicroChip(
                        icon: product.isLowStock
                            ? Icons.bolt_rounded
                            : Icons.check_rounded,
                        label: product.isLowStock
                            ? '${product.stockQty} left'
                            : 'In Stock',
                        fg: product.isLowStock
                            ? const Color(0xFF92400E)
                            : LutonColors.primaryGreen,
                        bg: product.isLowStock
                            ? const Color(0xFFFEF3C7)
                            : const Color(0xFFECFDF5),
                      ),
                    ),
                  ],
                ),

                const Spacer(),

                // 5. Signature Bold Crimson KES Price + Strikethrough Original.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: Text(
                        CurrencyFormatter.kes(product.effectivePrice),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: LutonColors.accentRed,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    if (product.hasDiscount) ...[
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          CurrencyFormatter.kes(product.price),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: LutonColors.inkMuted,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 7),

                // 6. Signature Website Dual Solid Action Row: Green "Shop" + Red "View".
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 32,
                        child: FilledButton(
                          onPressed: product.inStock
                              ? () {
                                  HapticFeedback.lightImpact();
                                  onAdd();
                                }
                              : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: quantityInCart > 0
                                ? LutonColors.primaryGreenDark
                                : LutonColors.primaryGreen,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.shopping_bag_outlined,
                                  size: 13,
                                ),
                                const SizedBox(width: 3),
                                const Text(
                                  'Shop',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (quantityInCart > 0) ...[
                                  const SizedBox(width: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4.5,
                                      vertical: 0.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.24),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '$quantityInCart',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: SizedBox(
                        height: 32,
                        child: FilledButton(
                          onPressed: onTap,
                          style: FilledButton.styleFrom(
                            backgroundColor: LutonColors.accentRed,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                          child: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.visibility_outlined,
                                  size: 13,
                                ),
                                SizedBox(width: 3),
                                Text(
                                  'View',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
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
        ),
      ),
      ),
    );
  }
}

class _TrustMicroChip extends StatelessWidget {
  const _TrustMicroChip({
    required this.icon,
    required this.label,
    required this.fg,
    required this.bg,
  });

  final IconData icon;
  final String label;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10.5, color: fg),
          const SizedBox(width: 2.5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9.2,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
