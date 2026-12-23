import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/app_router.dart';
import 'core/theme.dart';

void main() {
  runApp(
    const ProviderScope(
      child: LutonPharmacyApp(),
    ),
  );
}

class LutonPharmacyApp extends ConsumerWidget {
  const LutonPharmacyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Luton Hospital Pharmacy',
      debugShowCheckedModeBanner: false,
      theme: LutonTheme.lightTheme,
      scrollBehavior: const _LutonScrollBehavior(),
      routerConfig: router,
    );
  }
}

class _LutonScrollBehavior extends MaterialScrollBehavior {
  const _LutonScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}
