import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Official Luton Hospital Pharmacy brand emblem rendering the Luton favicon
/// logo inside a crisp rounded frame with a subtle fallback if unavailable.
class LutonBrandEmblem extends StatelessWidget {
  const LutonBrandEmblem({
    super.key,
    this.size = 40,
    this.radius,
    this.elevated = false,
  });

  final double size;
  final double? radius;
  final bool elevated;

  static const String _logoAsset = 'assets/icon/app_icon.png';

  @override
  Widget build(BuildContext context) {
    final borderRadius = radius ?? (size * 0.26);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF61A745),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.45),
          width: 1,
        ),
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.16),
                  blurRadius: size * 0.25,
                  offset: Offset(0, size * 0.1),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((borderRadius - 1).clamp(0.0, size)),
        child: Image.asset(
          _logoAsset,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, _, _) => Container(
            color: Colors.white,
            alignment: Alignment.center,
            child: Icon(
              Icons.local_pharmacy_rounded,
              color: LutonColors.primaryGreen,
              size: size * 0.56,
            ),
          ),
        ),
      ),
    );
  }
}
