import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/contact_launcher.dart';
import '../core/theme.dart';
import '../providers/app_bootstrap_provider.dart';

/// Compact, non-blocking Cookie & Privacy Consent banner displayed once until
/// the customer selects "Accept All" or "Essential Only".
class CookieConsentBanner extends ConsumerWidget {
  const CookieConsentBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bootstrap = ref.watch(appBootstrapProvider);
    if (!bootstrap.initialized || bootstrap.hasAcceptedCookies) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: LutonColors.hairline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: LutonColors.primaryGreenTint,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.cookie_outlined,
                  size: 16,
                  color: LutonColors.primaryGreenDark,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Cookies & Privacy Notice',
                  style: TextStyle(
                    fontSize: 12.8,
                    fontWeight: FontWeight.w800,
                    color: LutonColors.inkPrimary,
                  ),
                ),
              ),
              InkWell(
                onTap: () => ContactLauncher.openWebUrl(
                  context,
                  LutonBrandInfo.cookiePolicyUrl,
                ),
                child: const Text(
                  'Cookie Policy',
                  style: TextStyle(
                    fontSize: 11.2,
                    fontWeight: FontWeight.w700,
                    color: LutonColors.primaryGreen,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          const Text(
            'We use essential storage & cookies to keep your cart, Bolt Send delivery pin, and secure pharmacy session working.',
            style: TextStyle(
              fontSize: 11.3,
              height: 1.35,
              color: LutonColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 34,
                  child: OutlinedButton(
                    onPressed: () => ref
                        .read(appBootstrapProvider.notifier)
                        .setCookiesConsent('essential'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: LutonColors.inkSecondary,
                      side: const BorderSide(color: LutonColors.hairline),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Essential Only',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 34,
                  child: FilledButton(
                    onPressed: () => ref
                        .read(appBootstrapProvider.notifier)
                        .setCookiesConsent('all'),
                    style: FilledButton.styleFrom(
                      backgroundColor: LutonColors.primaryGreen,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Accept Cookies',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
