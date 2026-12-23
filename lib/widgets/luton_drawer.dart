import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme.dart';
import '../providers/catalog_provider.dart';
import 'luton_brand_emblem.dart';

class LutonDrawer extends ConsumerWidget {
  const LutonDrawer({
    super.key,
    required this.currentTabIndex,
    required this.selectedCategory,
    required this.needsPrescription,
    required this.onSelectTab,
    required this.onSelectCategory,
    required this.onAskAiPharmacist,
  });

  final int currentTabIndex;
  final String selectedCategory;
  final bool needsPrescription;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<String> onSelectCategory;
  final VoidCallback onAskAiPharmacist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final departments = ref
        .watch(catalogProvider)
        .categories
        .map((c) => c.name)
        .where((name) => name.trim().isNotEmpty)
        .toList();

    return Drawer(
      backgroundColor: LutonColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Branded Luton deep emerald drawer header.
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  LutonColors.emeraldDeep,
                  LutonColors.primaryGreenDark,
                  LutonColors.primaryGreen,
                ],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const LutonBrandEmblem(
                          size: 46,
                          radius: 13,
                          elevated: true,
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Luton Hospital',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  height: 1.15,
                                ),
                              ),
                              Text(
                                'PHARMACY',
                                style: TextStyle(
                                  color: Color(0xFFD1FAE5),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                          ),
                          tooltip: 'Close menu',
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.24),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_user_rounded,
                            size: 13,
                            color: Colors.white,
                          ),
                          SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              'PPB Licence: ${LutonBrandInfo.licenceNumber} • ${LutonBrandInfo.helpline}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Scrollable navigation & category shortcuts.
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 10),
              children: [
                const _DrawerSectionLabel('NAVIGATION'),
                _DrawerNavTile(
                  icon: Icons.home_rounded,
                  label: 'Home Storefront',
                  selected: currentTabIndex == 0,
                  onTap: () {
                    Navigator.of(context).pop();
                    onSelectTab(0);
                  },
                ),
                _DrawerNavTile(
                  icon: Icons.flash_on_rounded,
                  label: 'Flash Sales',
                  selected: false,
                  onTap: () {
                    Navigator.of(context).pop();
                    context.push('/flash-sales');
                  },
                ),
                _DrawerNavTile(
                  icon: Icons.storefront_rounded,
                  label: 'Shop All Medicines',
                  selected: false,
                  onTap: () {
                    Navigator.of(context).pop();
                    context.push('/shop');
                  },
                ),
                _DrawerNavTile(
                  icon: Icons.grid_view_rounded,
                  label: 'All Categories',
                  selected: currentTabIndex == 1,
                  onTap: () {
                    Navigator.of(context).pop();
                    onSelectTab(1);
                  },
                ),
                _DrawerNavTile(
                  icon: Icons.document_scanner_rounded,
                  label: 'Upload Prescription (Rx)',
                  selected: false,
                  trailingBadge: needsPrescription ? 'Required' : null,
                  onTap: () {
                    Navigator.of(context).pop();
                    context.push('/upload-rx');
                  },
                ),
                _DrawerNavTile(
                  icon: Icons.inbox_outlined,
                  label: 'Inbox & Messages',
                  selected: currentTabIndex == 2,
                  onTap: () {
                    Navigator.of(context).pop();
                    onSelectTab(2);
                  },
                ),
                _DrawerNavTile(
                  icon: Icons.notifications_none_rounded,
                  label: 'Notification Centre',
                  selected: false,
                  onTap: () {
                    Navigator.of(context).pop();
                    context.push('/notifications');
                  },
                ),
                _DrawerNavTile(
                  icon: Icons.shopping_cart_outlined,
                  label: 'My Pharmacy Cart',
                  selected: currentTabIndex == 3,
                  onTap: () {
                    Navigator.of(context).pop();
                    onSelectTab(3);
                  },
                ),
                _DrawerNavTile(
                  icon: Icons.receipt_long_rounded,
                  label: 'My Orders & Reorder',
                  selected: false,
                  onTap: () {
                    Navigator.of(context).pop();
                    context.push('/orders');
                  },
                ),
                _DrawerNavTile(
                  icon: Icons.location_on_outlined,
                  label: 'Branch & Region',
                  selected: false,
                  onTap: () {
                    Navigator.of(context).pop();
                    context.push('/region');
                  },
                ),
                _DrawerNavTile(
                  icon: Icons.person_rounded,
                  label: 'Account & Profile',
                  selected: currentTabIndex == 4,
                  onTap: () {
                    Navigator.of(context).pop();
                    onSelectTab(4);
                  },
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Divider(),
                ),
                const _DrawerSectionLabel('SHOP BY CATEGORY'),
                ...departments.map((category) {
                  final isSelected =
                      currentTabIndex == 0 && selectedCategory == category;
                  return _DrawerNavTile(
                    icon: _iconForCategory(category),
                    label: category,
                    selected: isSelected,
                    onTap: () {
                      Navigator.of(context).pop();
                      onSelectCategory(category);
                    },
                  );
                }),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Divider(),
                ),
                const _DrawerSectionLabel('PHARMACY SUPPORT'),
                _DrawerNavTile(
                  icon: Icons.auto_awesome_rounded,
                  label: 'Ask AI Pharmacist',
                  selected: false,
                  onTap: () {
                    Navigator.of(context).pop();
                    onAskAiPharmacist();
                  },
                ),
                _DrawerNavTile(
                  icon: Icons.support_agent_rounded,
                  label: 'Call Pharmacy Desk',
                  subtitle: '${LutonBrandInfo.helpline} (24/7)',
                  selected: false,
                  onTap: () {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Luton Pharmacy Desk: ${LutonBrandInfo.helpline} • ${LutonBrandInfo.email}',
                          ),
                        ),
                      );
                  },
                ),
              ],
            ),
          ),

          // Bottom drawer compliance bar.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: const BoxDecoration(
              color: LutonColors.background,
              border: Border(
                top: BorderSide(color: LutonColors.border),
              ),
            ),
            child: const SafeArea(
              top: false,
              child: Row(
                children: [
                  Icon(
                    Icons.local_hospital_rounded,
                    size: 16,
                    color: LutonColors.primaryGreen,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Luton Hospital, Nairobi • PPB Licensed',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: LutonColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static IconData _iconForCategory(String category) {
    switch (category) {
      case 'Pain Relief':
        return Icons.healing_rounded;
      case 'Allergy':
        return Icons.air_rounded;
      case 'Antibiotics':
        return Icons.medication_rounded;
      case 'Vitamins':
        return Icons.wb_sunny_rounded;
      case 'Baby Care':
        return Icons.child_care_rounded;
      case 'Devices':
        return Icons.monitor_heart_rounded;
      default:
        return Icons.local_pharmacy_outlined;
    }
  }
}

class _DrawerSectionLabel extends StatelessWidget {
  const _DrawerSectionLabel(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 16, 4),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
          color: LutonColors.textMuted,
        ),
      ),
    );
  }
}

class _DrawerNavTile extends StatelessWidget {
  const _DrawerNavTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.trailingBadge,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final String? trailingBadge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: selected ? LutonColors.primarySoftGreen : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected
                      ? LutonColors.primaryGreen
                      : LutonColors.textSecondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected
                              ? LutonColors.primaryDarkGreen
                              : LutonColors.textPrimary,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            fontSize: 11,
                            color: LutonColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailingBadge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: LutonColors.accentSoftRed,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      trailingBadge!,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: LutonColors.accentRed,
                      ),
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
