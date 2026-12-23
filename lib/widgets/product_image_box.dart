import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/media_url.dart';
import '../core/theme.dart';
import '../models/product.dart';

/// Reusable studio product image widget matching Section 3 of the specification:
/// uses [BoxFit.contain] on a `#F8FAFC` / `#F9FAFB` padded frame with `#E5E7EB`
/// border, fade-in `frameBuilder`, once-per-URL `debugPrint` logging on errors,
/// optional corner badge, and a compact medical cross/capsule fallback.
class LutonProductImage extends StatelessWidget {
  const LutonProductImage({
    super.key,
    required this.url,
    this.category = '',
    this.fit = BoxFit.contain,
    this.padding = const EdgeInsets.all(8),
    this.borderRadius = const BorderRadius.all(Radius.circular(10)),
    this.height,
    this.width,
    this.aspectRatio,
    this.iconSize = 24,
    this.showBorder = true,
    this.badgeText,
    this.badgeColor,
  });

  final String url;
  final String category;
  final BoxFit fit;
  final EdgeInsetsGeometry padding;
  final BorderRadiusGeometry borderRadius;
  final double? height;
  final double? width;
  final double? aspectRatio;
  final double iconSize;
  final bool showBorder;
  final String? badgeText;
  final Color? badgeColor;

  static final Set<String> _loggedFailedUrls = <String>{};

  static void _logImageFailureOnce(String resolvedUrl, Object error) {
    if (!kDebugMode) return;
    if (_loggedFailedUrls.add(resolvedUrl)) {
      debugPrint(
        '[LutonProductImage] Failed to load ($resolvedUrl): $error',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final normalizedUrl = MediaUrlResolver.resolve(url);

    final imageWidget = normalizedUrl.isNotEmpty
        ? Image.network(
            normalizedUrl,
            fit: fit,
            filterQuality: FilterQuality.medium,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded) return child;
              return AnimatedOpacity(
                opacity: frame == null ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                child: child,
              );
            },
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Stack(
                fit: StackFit.expand,
                children: [
                  const _ShimmerPlaceholder(),
                  child,
                ],
              );
            },
            errorBuilder: (context, error, stackTrace) {
              _logImageFailureOnce(normalizedUrl, error);
              return _CompactMedicalFallback(
                category: category,
                iconSize: iconSize,
              );
            },
          )
        : _CompactMedicalFallback(
            category: category,
            iconSize: iconSize,
          );

    final content = Container(
      width: width ?? double.infinity,
      height: aspectRatio == null ? height : null,
      decoration: BoxDecoration(
        color: LutonColors.imageStageBg,
        borderRadius: borderRadius,
        border: showBorder
            ? Border.all(color: LutonColors.hairline, width: 1)
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: padding,
            child: imageWidget,
          ),
          if (badgeText != null && badgeText!.trim().isNotEmpty)
            Positioned(
              top: 6,
              left: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeColor ?? LutonColors.primaryGreen,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeText!,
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
    );

    if (aspectRatio != null) {
      return AspectRatio(
        aspectRatio: aspectRatio!,
        child: content,
      );
    }
    return content;
  }
}

/// Alias preserving backwards compatibility with existing callers.
class ProductImageBox extends StatelessWidget {
  const ProductImageBox({
    super.key,
    required this.imageUrl,
    this.category = '',
    this.height,
    this.width,
    this.aspectRatio,
    this.padding = const EdgeInsets.all(8),
    this.borderRadius = const BorderRadius.all(Radius.circular(10)),
    this.iconSize = 24,
    this.showBorder = true,
  });

  final String imageUrl;
  final String category;
  final double? height;
  final double? width;
  final double? aspectRatio;
  final EdgeInsetsGeometry padding;
  final BorderRadiusGeometry borderRadius;
  final double iconSize;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    return LutonProductImage(
      url: imageUrl,
      category: category,
      height: height,
      width: width,
      aspectRatio: aspectRatio,
      padding: padding,
      borderRadius: borderRadius,
      iconSize: iconSize,
      showBorder: showBorder,
    );
  }
}

/// Live stock badge pill (`In Stock (12)` green / `Low Stock (3 left)` amber).
class StockStatusBadge extends StatelessWidget {
  const StockStatusBadge({
    super.key,
    required this.product,
    this.compact = true,
  });

  final Product product;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final status = product.stockStatus;
    final isLow = status == StockStatus.lowStock;
    final isOut = status == StockStatus.outOfStock;

    final fg = isOut
        ? LutonColors.accentRed
        : (isLow ? LutonColors.amberWarn : LutonColors.primaryGreenDark);
    final dotColor = isOut
        ? LutonColors.accentRed
        : (isLow ? LutonColors.amberRating : LutonColors.primaryGreen);
    final bg = isOut
        ? LutonColors.rxBadgeBg
        : (isLow ? const Color(0xFFFEF3C7) : LutonColors.otcBadgeBg);
    final border = isOut
        ? LutonColors.rxBadgeBorder
        : (isLow ? const Color(0xFFFDE68A) : LutonColors.otcBadgeBorder);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 10,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 5.5 : 7,
            height: compact ? 5.5 : 7,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              compact
                  ? product.stockBadgeLabel
                  : 'In Stock: ${product.stockQuantity} units',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 9.5 : 12,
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

class _ShimmerPlaceholder extends StatefulWidget {
  const _ShimmerPlaceholder();

  @override
  State<_ShimmerPlaceholder> createState() => _ShimmerPlaceholderState();
}

class _ShimmerPlaceholderState extends State<_ShimmerPlaceholder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final color = Color.lerp(
          const Color(0xFFF3F4F6),
          const Color(0xFFE5E7EB),
          _controller.value,
        );
        return Container(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(6),
          ),
        );
      },
    );
  }
}

/// Compact medical cross/capsule fallback — never oversized clip-art.
class _CompactMedicalFallback extends StatelessWidget {
  const _CompactMedicalFallback({
    required this.category,
    required this.iconSize,
  });

  final String category;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final lower = category.toLowerCase();
    final icon = lower.contains('antibiotic')
        ? Icons.vaccines_outlined
        : lower.contains('device')
            ? Icons.monitor_heart_outlined
            : lower.contains('baby')
                ? Icons.child_care_outlined
                : lower.contains('vitamin')
                    ? Icons.wb_sunny_outlined
                    : Icons.medication_outlined;

    final clampedIcon = iconSize.clamp(18.0, 28.0);

    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: clampedIcon,
              color: LutonColors.inkMuted,
            ),
            if (clampedIcon >= 24) ...[
              const SizedBox(height: 3),
              const Text(
                'Luton Rx',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: LutonColors.inkMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
