import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme.dart';
import '../providers/app_bootstrap_provider.dart';
import '../widgets/luton_brand_emblem.dart';

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.primaryIcon,
    required this.secondaryIcon,
    required this.highlightChip,
    required this.accentColor,
  });

  final String badge;
  final String title;
  final String subtitle;
  final IconData primaryIcon;
  final IconData secondaryIcon;
  final String highlightChip;
  final Color accentColor;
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
      badge: 'PPB LICENSED HOSPITAL',
      title: 'Verified Hospital\nPharmacy',
      subtitle:
          'Shop 100% authentic medicines, vitamins, baby care, and diagnostics dispensed directly from Luton Hospital stock.',
      primaryIcon: Icons.local_pharmacy_rounded,
      secondaryIcon: Icons.verified_user_rounded,
      highlightChip: 'Direct Hospital Supply',
      accentColor: LutonColors.primaryGreen,
    ),
    _OnboardingSlideData(
      badge: 'NGONG ROAD • BOLT SEND',
      title: 'Fast Bolt Send &\nCounter Pickup',
      subtitle:
          'Collect ready-packed orders at China Centre, Ngong Road, or enjoy fast live-priced Bolt Send delivery across Nairobi.',
      primaryIcon: Icons.local_shipping_rounded,
      secondaryIcon: Icons.location_on_rounded,
      highlightChip: 'Free Pickup • Fast Riders',
      accentColor: LutonColors.primaryDarkGreen,
    ),
    _OnboardingSlideData(
      badge: 'COMPLIANCE FIRST',
      title: 'Upload Rx for\nPharmacist Review',
      subtitle:
          'Snap or upload your doctor\'s prescription in seconds. Licensed pharmacists verify before dispensing and notify you fast.',
      primaryIcon: Icons.document_scanner_rounded,
      secondaryIcon: Icons.medical_services_rounded,
      highlightChip: '5–10 Min Rx Review',
      accentColor: LutonColors.accentRed,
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
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else {
      _completeAndGo('/auth');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLastSlide = _currentPage == _slides.length - 1;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: LutonColors.surface,
        body: SafeArea(
          child: Column(
            children: [
              // Top bar with Luton mark & Skip button.
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
                child: Row(
                  children: [
                    const LutonBrandEmblem(size: 36, radius: 10),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Luton Hospital Pharmacy',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: LutonColors.textPrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _completeAndGo('/home'),
                      style: TextButton.styleFrom(
                        foregroundColor: LutonColors.textSecondary,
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

              // 3-Slide PageView.
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: (index) =>
                      setState(() => _currentPage = index),
                  itemBuilder: (context, index) {
                    return _OnboardingSlide(data: _slides[index]);
                  },
                ),
              ),

              // Bottom dot indicators + primary & secondary CTAs.
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_slides.length, (index) {
                        final active = index == _currentPage;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: active ? 28 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: active
                                ? LutonColors.primaryGreen
                                : LutonColors.border,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton(
                        onPressed: _handleNext,
                        style: FilledButton.styleFrom(
                          backgroundColor: LutonColors.primaryGreen,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              isLastSlide ? 'Get Started' : 'Next',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              isLastSlide
                                  ? Icons.check_circle_outline_rounded
                                  : Icons.arrow_forward_rounded,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => _completeAndGo('/home'),
                      style: TextButton.styleFrom(
                        foregroundColor: LutonColors.primaryDarkGreen,
                      ),
                      child: const Text(
                        'Browse Store as Guest',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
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

class _OnboardingSlide extends StatelessWidget {
  const _OnboardingSlide({required this.data});

  final _OnboardingSlideData data;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 12),
      child: Column(
        children: [
          // Circular/framed green & white brand artwork card.
          Container(
            width: double.infinity,
            height: 270,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFE9F8EF),
                  Color(0xFFF6FBF8),
                ],
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: LutonColors.primaryGreen.withValues(alpha: 0.16),
                width: 1.5,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  top: -24,
                  right: -24,
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: LutonColors.primaryGreen.withValues(alpha: 0.08),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -30,
                  left: -20,
                  child: Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: data.accentColor.withValues(alpha: 0.08),
                    ),
                  ),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 136,
                          height: 136,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            border: Border.all(
                              color: LutonColors.primaryGreen
                                  .withValues(alpha: 0.25),
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: LutonColors.primaryGreen
                                    .withValues(alpha: 0.14),
                                blurRadius: 24,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Icon(
                            data.primaryIcon,
                            size: 62,
                            color: data.accentColor,
                          ),
                        ),
                        Positioned(
                          bottom: 2,
                          right: 2,
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: LutonColors.primaryGreen,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                            ),
                            child: Icon(
                              data.secondaryIcon,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: LutonColors.border),
                      ),
                      child: Text(
                        data.highlightChip,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: LutonColors.primaryDarkGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: LutonColors.primarySoftGreen,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              data.badge,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: LutonColors.primaryDarkGreen,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            data.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 25,
              height: 1.18,
              fontWeight: FontWeight.w800,
              color: LutonColors.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            data.subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: LutonColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
