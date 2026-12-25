import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme.dart';
import '../providers/app_bootstrap_provider.dart';
import '../widgets/luton_brand_emblem.dart';

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.index,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.badgeBg,
  });

  final int index;
  final String badge;
  final String title;
  final String subtitle;
  final Color accentColor;
  final Color badgeBg;
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const List<_OnboardingSlideData> _slides = [
    _OnboardingSlideData(
      index: 0,
      badge: 'PPB LICENSED • ${LutonBrandInfo.licenceNumber}',
      title: 'Verified Hospital\nPharmacy',
      subtitle:
          'Shop 100% genuine medicines, supplements, baby care, and diagnostics dispensed directly from Luton Hospital stock.',
      accentColor: LutonColors.primaryGreen,
      badgeBg: LutonColors.primaryGreenTint,
    ),
    _OnboardingSlideData(
      index: 1,
      badge: 'CHINA CENTRE • BOLT SEND',
      title: 'Live Bolt Delivery &\nFree Counter Pickup',
      subtitle:
          'Pin your apartment or office with GPS for instant live Bolt Send fares, or pick up free in 15 mins at China Centre, Ngong Road.',
      accentColor: Color(0xFF0F766E),
      badgeBg: Color(0xFFCCFBF1),
    ),
    _OnboardingSlideData(
      index: 2,
      badge: 'PHARMACIST VERIFIED',
      title: 'Upload Rx & Pay\nSafely with M-Pesa',
      subtitle:
          'Snap your doctor\'s prescription for fast 5–10 minute pharmacist review and instant verified M-Pesa STK checkout.',
      accentColor: LutonColors.accentRed,
      badgeBg: Color(0xFFFEE2E2),
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _completeAndGo(String route) async {
    await ref.read(appBootstrapProvider.notifier).markOnboardingSeen();
    if (!mounted) return;
    context.go(route);
  }

  void _handleNext() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    } else {
      _completeAndGo('/auth');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLastSlide = _currentPage == _slides.length - 1;
    final activeSlide = _slides[_currentPage];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              // Clean executive top header bar
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 12, 4),
                child: Row(
                  children: [
                    const LutonBrandEmblem(size: 36, radius: 10),
                    const SizedBox(width: 9),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Luton Hospital',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: LutonColors.primaryGreen,
                              height: 1.08,
                            ),
                          ),
                          Text(
                            'PHARMACY',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.3,
                              color: LutonColors.accentRed,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => _completeAndGo('/home'),
                      style: TextButton.styleFrom(
                        foregroundColor: LutonColors.inkSecondary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      child: const Text(
                        'Skip',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 3-Slide Interactive Showcase
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: (index) =>
                      setState(() => _currentPage = index),
                  itemBuilder: (context, index) {
                    return _OnboardingSlideView(data: _slides[index]);
                  },
                ),
              ),

              // Bottom Progress Dots & Primary Action Area
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_slides.length, (index) {
                        final isActive = index == _currentPage;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          height: 7,
                          width: isActive ? 26 : 7,
                          decoration: BoxDecoration(
                            color: isActive
                                ? activeSlide.accentColor
                                : LutonColors.border,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _handleNext,
                        style: FilledButton.styleFrom(
                          backgroundColor: activeSlide.accentColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              isLastSlide ? 'Get Started' : 'Next',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              isLastSlide
                                  ? Icons.arrow_forward_rounded
                                  : Icons.chevron_right_rounded,
                              size: 19,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 36,
                      child: isLastSlide
                          ? TextButton(
                              onPressed: () => _completeAndGo('/home'),
                              child: const Text(
                                'Browse Storefront as Guest',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: LutonColors.inkSecondary,
                                ),
                              ),
                            )
                          : Center(
                              child: Text(
                                'Step ${_currentPage + 1} of ${_slides.length}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: LutonColors.inkMuted,
                                ),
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
    );
  }
}

class _OnboardingSlideView extends StatelessWidget {
  const _OnboardingSlideView({required this.data});

  final _OnboardingSlideData data;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 520;
        final heroHeight = compact ? 220.0 : 272.0;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 10),
          child: Column(
            children: [
              // Rich layered custom visual card (unique per slide)
              SizedBox(
                width: double.infinity,
                height: heroHeight,
                child: switch (data.index) {
                  0 => const _VerifiedPharmacyShowcase(),
                  1 => const _BoltDeliveryShowcase(),
                  _ => const _RxScannerShowcase(),
                },
              ),
              SizedBox(height: compact ? 18 : 26),

              // Clinical Pill Badge
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: data.badgeBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  data.badge,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: data.accentColor,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Editorial Title
              Text(
                data.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: compact ? 23 : 27,
                  height: 1.15,
                  fontWeight: FontWeight.w900,
                  color: LutonColors.inkPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 11),

              // Subtitle
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  data.subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.8,
                    height: 1.5,
                    color: LutonColors.inkSecondary,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Slide 1 Visual: Layered authentic hospital pharmacy card with floating badges.
class _VerifiedPharmacyShowcase extends StatelessWidget {
  const _VerifiedPharmacyShowcase();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFECFDF5),
            Color(0xFFD1FAE5),
            Color(0xFFF0FDF4),
          ],
        ),
        border: Border.all(color: LutonColors.otcBadgeBorder),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: -32,
            right: -28,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: LutonColors.primaryGreen.withValues(alpha: 0.12),
              ),
            ),
          ),
          Positioned(
            bottom: -36,
            left: -26,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: LutonColors.accentRed.withValues(alpha: 0.08),
              ),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Main crisp pharmacy card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color:
                              LutonColors.primaryGreen.withValues(alpha: 0.14),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: LutonColors.primaryGreenTint,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: const Icon(
                            Icons.local_pharmacy_rounded,
                            color: LutonColors.primaryGreen,
                            size: 30,
                          ),
                        ),
                        const SizedBox(width: 13),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '100% Authentic Stock',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: LutonColors.inkPrimary,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Direct Luton Hospital supply • Batch verified',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: LutonColors.inkMuted,
                                  height: 1.25,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(
                            color: LutonColors.primaryGreen,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Floating highlight row
                  const Row(
                    children: [
                      Expanded(
                        child: _MiniInfoCard(
                          icon: Icons.medication_liquid_rounded,
                          iconColor: LutonColors.primaryGreenDark,
                          title: 'Live In-Stock',
                          subtitle: 'OTC & Rx meds',
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: _MiniInfoCard(
                          icon: Icons.support_agent_rounded,
                          iconColor: LutonColors.accentRed,
                          title: '24/7 Care',
                          subtitle: 'Licensed desk',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Slide 2 Visual: Stylized live Nairobi Bolt Send route from China Centre to GPS pin.
class _BoltDeliveryShowcase extends StatelessWidget {
  const _BoltDeliveryShowcase();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF0FDFA),
            Color(0xFFCCFBF1),
            Color(0xFFECFDF5),
          ],
        ),
        border: Border.all(color: const Color(0xFF99F6E4)),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -28,
            left: -20,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF0F766E).withValues(alpha: 0.10),
              ),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x140F766E),
                          blurRadius: 22,
                          offset: Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        const _RouteStopRow(
                          dotColor: LutonColors.primaryGreen,
                          label: 'DISPATCH PHARMACY',
                          place: 'China Centre, Ngong Road',
                          trailing: 'FREE PICKUP',
                          trailingColor: LutonColors.primaryGreenDark,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 11),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              width: 2,
                              height: 18,
                              color: LutonColors.otcBadgeBorder,
                            ),
                          ),
                        ),
                        const _RouteStopRow(
                          dotColor: LutonColors.accentRed,
                          label: 'LIVE GPS DOORSTEP',
                          place: 'Your Apartment or Office',
                          trailing: 'BOLT SEND',
                          trailingColor: Color(0xFF0F766E),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Row(
                    children: [
                      Expanded(
                        child: _MiniInfoCard(
                          icon: Icons.two_wheeler_rounded,
                          iconColor: Color(0xFF0F766E),
                          title: 'Bolt Motorbike',
                          subtitle: 'Fast live fare',
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: _MiniInfoCard(
                          icon: Icons.storefront_rounded,
                          iconColor: LutonColors.primaryGreenDark,
                          title: 'Counter Pickup',
                          subtitle: 'Ready in 15 min',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Slide 3 Visual: Digital Prescription Scanner + Pharmacist Approved & M-Pesa badges.
class _RxScannerShowcase extends StatelessWidget {
  const _RxScannerShowcase();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFFF5F5),
            Color(0xFFFEE2E2),
            Color(0xFFFFFBEB),
          ],
        ),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Stack(
        children: [
          Positioned(
            bottom: -30,
            right: -25,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: LutonColors.accentRed.withValues(alpha: 0.10),
              ),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: LutonColors.accentRed.withValues(alpha: 0.13),
                          blurRadius: 22,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: LutonColors.accentRed
                                  .withValues(alpha: 0.28),
                              width: 1.5,
                            ),
                          ),
                          child: const Icon(
                            Icons.document_scanner_rounded,
                            color: LutonColors.accentRed,
                            size: 27,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'Rx Verification',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: LutonColors.inkPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: LutonColors.primaryGreenTint,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      'APPROVED',
                                      style: TextStyle(
                                        fontSize: 8.8,
                                        fontWeight: FontWeight.w800,
                                        color: LutonColors.primaryGreenDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Reviewed by Luton Hospital Pharmacist in 5–10 mins',
                                style: TextStyle(
                                  fontSize: 11.4,
                                  color: LutonColors.inkMuted,
                                  height: 1.25,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Row(
                    children: [
                      Expanded(
                        child: _MiniInfoCard(
                          icon: Icons.camera_alt_rounded,
                          iconColor: LutonColors.accentRed,
                          title: 'Snap or Upload',
                          subtitle: 'Camera & gallery',
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: _MiniInfoCard(
                          icon: Icons.phone_android_rounded,
                          iconColor: LutonColors.primaryGreenDark,
                          title: 'M-Pesa STK',
                          subtitle: 'Instant confirm',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniInfoCard extends StatelessWidget {
  const _MiniInfoCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.8,
                    fontWeight: FontWeight.w800,
                    color: LutonColors.inkPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: LutonColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RouteStopRow extends StatelessWidget {
  const _RouteStopRow({
    required this.dotColor,
    required this.label,
    required this.place,
    required this.trailing,
    required this.trailingColor,
  });

  final Color dotColor;
  final String label;
  final String place;
  final String trailing;
  final Color trailingColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: dotColor.withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 9.2,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: LutonColors.inkMuted,
                ),
              ),
              Text(
                place,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: LutonColors.inkPrimary,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: trailingColor.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            trailing,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: trailingColor,
            ),
          ),
        ),
      ],
    );
  }
}
