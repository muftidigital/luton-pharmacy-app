import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/cart_provider.dart';
import '../screens/auth_screen.dart';
import '../screens/cart_screen.dart';
import '../screens/checkout_screen.dart';
import '../screens/flash_sales_screen.dart';
import '../screens/main_shell.dart';
import '../screens/notifications_screen.dart';
import '../screens/onboarding_screen.dart';
import '../screens/orders_screen.dart';
import '../screens/product_detail_screen.dart';
import '../screens/region_branch_screen.dart';
import '../screens/shop_screen.dart';
import '../screens/splash_screen.dart';
import '../screens/upload_rx_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) => _fadePage(
          state,
          const OnboardingScreen(),
        ),
      ),
      GoRoute(
        path: '/region',
        builder: (context, state) => const RegionBranchScreen(),
      ),
      GoRoute(
        path: '/auth',
        builder: (context, state) => AuthScreen(
          redirectTo: state.uri.queryParameters['from'],
          initialRegister: state.uri.queryParameters['mode'] == 'register',
        ),
      ),
      GoRoute(
        path: '/home',
        pageBuilder: (context, state) {
          final tabParam = int.tryParse(state.uri.queryParameters['tab'] ?? '');
          return _fadePage(
            state,
            MainShell(initialTab: tabParam),
          );
        },
      ),
      GoRoute(
        path: '/categories',
        redirect: (_, _) => '/home?tab=1',
      ),
      GoRoute(
        path: '/messages',
        redirect: (_, _) => '/home?tab=2',
      ),
      GoRoute(
        path: '/inbox',
        redirect: (_, _) => '/home?tab=2',
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/profile',
        redirect: (_, _) => '/home?tab=4',
      ),
      GoRoute(
        path: '/shop',
        builder: (context, state) {
          final qp = state.uri.queryParameters;
          return ShopScreen(
            initialFilter: qp['filter'] ?? 'all',
            initialCategoryId: qp['categoryId'],
            initialCategoryName: qp['categoryName'],
            initialBrandId: qp['brandId'],
            initialBrandName: qp['brandName'],
            initialQuery: qp['q'] ?? '',
          );
        },
      ),
      GoRoute(
        path: '/flash-sales',
        builder: (context, state) => const FlashSalesScreen(),
      ),
      GoRoute(
        path: '/upload-rx',
        builder: (context, state) => const UploadRxScreen(),
      ),
      GoRoute(
        path: '/product/:id',
        builder: (context, state) => ProductDetailScreen(
          productId: state.pathParameters['id'] ?? '',
        ),
      ),
      GoRoute(
        path: '/cart',
        builder: (context, state) => const CartScreen(),
      ),
      GoRoute(
        path: '/checkout',
        redirect: (context, state) {
          final items = ref.read(cartProvider);
          if (items.isEmpty) {
            return '/cart';
          }
          return null;
        },
        builder: (context, state) => const CheckoutScreen(),
      ),
      GoRoute(
        path: '/orders',
        builder: (context, state) => OrdersScreen(
          initialStatusTab: state.uri.queryParameters['status'],
        ),
      ),
      GoRoute(
        path: '/order-confirmation/:id',
        builder: (context, state) => OrderConfirmationScreen(
          orderId: state.pathParameters['id'] ?? '',
        ),
      ),
    ],
  );
});

CustomTransitionPage<void> _fadePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 240),
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      );
    },
  );
}
