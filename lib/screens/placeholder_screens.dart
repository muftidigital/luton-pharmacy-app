import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../providers/cart_provider.dart';

class _PlaceholderScaffold extends StatelessWidget {
  const _PlaceholderScaffold({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.badgeText,
    this.accentColor = LutonColors.primaryGreen,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String? badgeText;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 32, color: accentColor),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: LutonColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: LutonColors.textSecondary,
                    ),
                  ),
                  if (badgeText != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: LutonColors.rxBadgeBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: LutonColors.rxBadgeBorder),
                      ),
                      child: Text(
                        badgeText!,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: LutonColors.accentRed,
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
    );
  }
}

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _PlaceholderScaffold(
      title: 'Categories',
      subtitle:
          'Browse Pain Relief, Allergy, Antibiotics, Vitamins, Baby Care, and Medical Devices by aisle.',
      icon: Icons.grid_view_rounded,
    );
  }
}

class UploadRxScreen extends ConsumerWidget {
  const UploadRxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final needsRx = ref.watch(needsPrescriptionProvider);
    return _PlaceholderScaffold(
      title: 'Upload Prescription (Rx)',
      subtitle:
          'Snap a photo or upload a doctor\'s prescription for pharmacist verification and fast pickup at Luton Hospital.',
      icon: Icons.document_scanner_rounded,
      accentColor: needsRx ? LutonColors.accentRed : LutonColors.primaryGreen,
      badgeText: needsRx
          ? 'Prescription required for Rx items in your cart'
          : null,
    );
  }
}

class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _PlaceholderScaffold(
      title: 'My Orders',
      subtitle:
          'Track active pharmacy orders, prescription verification status, and one-tap reorders.',
      icon: Icons.receipt_long_rounded,
    );
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _PlaceholderScaffold(
      title: 'Profile',
      subtitle:
          'Manage patient details, insurance / NHIF & SHA info, saved addresses, and Luton Hospital pickup preferences.',
      icon: Icons.person_rounded,
    );
  }
}
