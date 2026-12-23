import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'theme.dart';

/// Launches external WhatsApp chat (`+254726510000`) or direct phone dialer
/// (`0111 003 400`) safely across Android, iOS, and Web.
abstract final class ContactLauncher {
  static Future<void> openWhatsApp(
    BuildContext context, {
    String message =
        'Hello Luton Hospital Pharmacy, I need assistance with medicines/prescription.',
  }) async {
    final encoded = Uri.encodeComponent(message);
    final nativeUri = Uri.parse(
      'whatsapp://send?phone=${LutonBrandInfo.whatsappDigits}&text=$encoded',
    );
    final webUri = Uri.parse(
      'https://wa.me/${LutonBrandInfo.whatsappDigits}?text=$encoded',
    );

    try {
      if (await canLaunchUrl(nativeUri)) {
        final ok = await launchUrl(
          nativeUri,
          mode: LaunchMode.externalApplication,
        );
        if (ok) return;
      }
      final ok = await launchUrl(
        webUri,
        mode: LaunchMode.externalApplication,
      );
      if (ok) return;
    } catch (_) {
      // Fall through to helpful user notice.
    }

    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'WhatsApp Luton Pharmacy on ${LutonBrandInfo.whatsappDisplay}',
          ),
        ),
      );
  }

  static Future<void> callHelpline(BuildContext context) async {
    final telUri = Uri(scheme: 'tel', path: LutonBrandInfo.helplineIntl);
    try {
      final ok = await launchUrl(telUri);
      if (ok) return;
    } catch (_) {
      // Fall through to helpful user notice.
    }

    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Call Luton Pharmacy on ${LutonBrandInfo.helpline}'),
        ),
      );
  }

  static Future<void> openWebUrl(
    BuildContext context,
    String url, {
    String? fallbackLabel,
  }) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      try {
        final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (ok) return;
      } catch (_) {
        // Fall through to notice.
      }
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(fallbackLabel ?? 'Visit $url'),
        ),
      );
  }
}
