import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../models/prescription_record.dart';
import '../providers/cart_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/notifications_provider.dart';
import '../providers/orders_provider.dart';
import '../providers/prescriptions_provider.dart';
import '../widgets/cookie_consent_banner.dart';
import '../widgets/luton_assistant_sheet.dart';
import '../widgets/luton_drawer.dart';
import 'cart_screen.dart';
import 'categories_screen.dart';
import 'home_screen.dart';
import 'messages_screen.dart';
import 'profile_screen.dart';

/// 5-tab primary shell aligned to Section 7:
/// 0: Home, 1: Categories, 2: Messages / Rx, 3: Cart, 4: Account.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({
    super.key,
    this.initialTab,
  });

  final int? initialTab;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  DateTime? _lastBackPressed;

  @override
  void initState() {
    super.initState();
    final tab = widget.initialTab;
    if (tab != null && tab >= 0 && tab <= 4) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(activeTabProvider.notifier).select(tab);
      });
    }
  }

  @override
  void didUpdateWidget(covariant MainShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    final tab = widget.initialTab;
    if (tab != null &&
        tab != oldWidget.initialTab &&
        tab >= 0 &&
        tab <= 4) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(activeTabProvider.notifier).select(tab);
      });
    }
  }

  void _selectTab(int index) {
    ref.read(activeTabProvider.notifier).select(index);
  }

  void _selectCategoryFromDrawer(String category) {
    ref.read(selectedCategoryProvider.notifier).select(category);
    ref.read(activeTabProvider.notifier).select(0);
  }

  void _showPharmacistSupport() {
    LutonAssistantSheet.show(context);
  }

  void _handleBackPress() {
    // 1. Close drawer if open.
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
      return;
    }

    // 2. Return to Home tab instead of closing the app from inner tabs.
    final currentIndex = ref.read(activeTabProvider);
    if (currentIndex != 0) {
      _selectTab(0);
      return;
    }

    // 3. Double-tap back on Home tab to exit cleanly.
    final now = DateTime.now();
    if (_lastBackPressed == null ||
        now.difference(_lastBackPressed!) > const Duration(seconds: 2)) {
      _lastBackPressed = now;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            duration: Duration(seconds: 2),
            content: Text('Press back again to exit Luton Pharmacy'),
          ),
        );
      return;
    }

    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(activeTabProvider);
    final selectedCategory = ref.watch(selectedCategoryProvider);
    final needsRx = ref.watch(needsPrescriptionProvider);
    final cartCount = ref.watch(cartCountProvider);
    final prescriptions = ref.watch(prescriptionsProvider);
    final incompleteOrders = ref.watch(incompleteOrdersProvider);
    final unreadNotifications = ref.watch(unreadNotificationCountProvider);
    final hasUnreadInbox = needsRx ||
        incompleteOrders.isNotEmpty ||
        unreadNotifications > 0 ||
        prescriptions.any(
          (rx) =>
              rx.status == PrescriptionStatus.pending ||
              rx.status == PrescriptionStatus.needsClarification,
        );

    final pages = <Widget>[
      HomeScreen(
        onNavigateToTab: _selectTab,
        onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
        selectedCategory: selectedCategory,
        onCategoryChanged: (category) =>
            ref.read(selectedCategoryProvider.notifier).select(category),
      ),
      const CategoriesScreen(),
      const MessagesScreen(),
      const CartScreen(isEmbeddedInShell: true),
      const ProfileScreen(),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBackPress();
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        drawer: LutonDrawer(
          currentTabIndex: currentIndex,
          selectedCategory: selectedCategory,
          needsPrescription: needsRx,
          onSelectTab: _selectTab,
          onSelectCategory: _selectCategoryFromDrawer,
          onAskAiPharmacist: _showPharmacistSupport,
        ),
        body: Stack(
          children: [
            IndexedStack(
              index: currentIndex,
              children: pages,
            ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: CookieConsentBanner(),
            ),
          ],
        ),
        bottomNavigationBar: _LutonBottomBar(
          currentIndex: currentIndex,
          cartCount: cartCount,
          hasMessageBadge: hasUnreadInbox,
          onTap: _selectTab,
        ),
      ),
    );
  }
}

class _LutonBottomBar extends StatelessWidget {
  const _LutonBottomBar({
    required this.currentIndex,
    required this.cartCount,
    required this.hasMessageBadge,
    required this.onTap,
  });

  final int currentIndex;
  final int cartCount;
  final bool hasMessageBadge;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: LutonColors.cardWhite,
        border: Border(
          top: BorderSide(color: LutonColors.hairline, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 12,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              _NavItem(
                label: 'Home',
                icon: Icons.home_outlined,
                activeIcon: Icons.home_rounded,
                selected: currentIndex == 0,
                onTap: () => onTap(0),
              ),
              _NavItem(
                label: 'Categories',
                icon: Icons.grid_view_outlined,
                activeIcon: Icons.grid_view_rounded,
                selected: currentIndex == 1,
                onTap: () => onTap(1),
              ),
              _NavItem(
                label: 'Inbox',
                icon: Icons.inbox_outlined,
                activeIcon: Icons.inbox_rounded,
                selected: currentIndex == 2,
                showDot: hasMessageBadge,
                onTap: () => onTap(2),
              ),
              _NavItem(
                label: 'Cart',
                icon: Icons.shopping_cart_outlined,
                activeIcon: Icons.shopping_cart_rounded,
                selected: currentIndex == 3,
                badgeCount: cartCount,
                onTap: () => onTap(3),
              ),
              _NavItem(
                label: 'Account',
                icon: Icons.person_outline_rounded,
                activeIcon: Icons.person_rounded,
                selected: currentIndex == 4,
                onTap: () => onTap(4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
    this.showDot = false,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final color = selected ? LutonColors.primaryGreenDark : LutonColors.inkMuted;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: selected
                      ? LutonColors.primaryGreenTint
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      selected ? activeIcon : icon,
                      color: selected
                          ? LutonColors.primaryGreen
                          : LutonColors.inkSecondary,
                      size: 22,
                    ),
                    if (badgeCount > 0)
                      Positioned(
                        right: -10,
                        top: -5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4.5,
                            vertical: 1,
                          ),
                          constraints: const BoxConstraints(minWidth: 16),
                          decoration: BoxDecoration(
                            color: LutonColors.accentRed,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white, width: 1.2),
                          ),
                          child: Text(
                            badgeCount > 99 ? '99+' : '$badgeCount',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      )
                    else if (showDot)
                      Positioned(
                        right: -3,
                        top: -2,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: LutonColors.accentRed,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.2),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
