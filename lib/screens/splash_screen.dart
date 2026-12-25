import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme.dart';
import '../providers/app_bootstrap_provider.dart';
import '../widgets/luton_brand_emblem.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({
    super.key,
    this.minDisplayDuration = const Duration(milliseconds: 1500),
  });

  final Duration minDisplayDuration;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<Offset> _textSlide;
  late final Animation<double> _textFade;
  late final Animation<double> _progressAnim;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    );

    _logoFade = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    );

    _logoScale = Tween<double>(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutBack),
      ),
    );

    _textFade = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.28, 0.72, curve: Curves.easeOut),
    );

    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.18),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.28, 0.72, curve: Curves.easeOutCubic),
      ),
    );

    _progressAnim = Tween<double>(begin: 0.12, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.15, 1.0, curve: Curves.easeInOutCubic),
      ),
    );

    _animController.forward();
    unawaited(_bootstrapAndNavigate());
  }

  Future<void> _bootstrapAndNavigate() async {
    final bootstrapFuture =
        ref.read(appBootstrapProvider.notifier).runStartupChecks();
    final minDelayFuture = Future<void>.delayed(widget.minDisplayDuration);

    final results = await Future.wait<dynamic>([
      bootstrapFuture,
      minDelayFuture,
    ]);

    if (!mounted || _navigated) return;
    _navigated = true;

    final bootstrapState = results.first as AppBootstrapState;
    if (bootstrapState.seenOnboarding) {
      context.go('/home');
    } else {
      context.go('/onboarding');
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(
          children: [
            // Crisp clinical gradient canvas (bright white with soft emerald aura)
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFFFFFFF),
                      Color(0xFFF4FBF6),
                      Color(0xFFE9F7EE),
                    ],
                  ),
                ),
              ),
            ),

            // Top-right soft emerald architectural ring
            Positioned(
              top: -90,
              right: -70,
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      LutonColors.primaryGreen.withValues(alpha: 0.14),
                      LutonColors.primaryGreen.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),

            // Subtle geometric outline ring top-right
            Positioned(
              top: -40,
              right: -30,
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: LutonColors.primaryGreen.withValues(alpha: 0.10),
                    width: 1.5,
                  ),
                ),
              ),
            ),

            // Bottom-left delicate clinical red ambient glow
            Positioned(
              bottom: -85,
              left: -65,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      LutonColors.accentRed.withValues(alpha: 0.09),
                      LutonColors.accentRed.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),

            // Foreground content
            SafeArea(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
                child: Column(
                  children: [
                    // Top subtle PPB badge pill
                    FadeTransition(
                      opacity: _textFade,
                      child: Align(
                        alignment: Alignment.center,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: LutonColors.otcBadgeBorder,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x0A0F172A),
                                blurRadius: 10,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.verified_user_rounded,
                                size: 13.5,
                                color: LutonColors.primaryGreen,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'PPB LICENSED • ${LutonBrandInfo.licenceNumber}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: LutonColors.primaryGreenDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const Spacer(flex: 3),

                    // Center Emblem Showcase with layered rings & corner medical badge
                    FadeTransition(
                      opacity: _logoFade,
                      child: ScaleTransition(
                        scale: _logoScale,
                        child: Stack(
                          alignment: Alignment.center,
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 152,
                              height: 152,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: LutonColors.primaryGreen
                                    .withValues(alpha: 0.06),
                                border: Border.all(
                                  color: LutonColors.primaryGreen
                                      .withValues(alpha: 0.14),
                                  width: 1.2,
                                ),
                              ),
                            ),
                            Container(
                              width: 122,
                              height: 122,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(32),
                                border: Border.all(
                                  color: LutonColors.otcBadgeBorder,
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: LutonColors.primaryGreen
                                        .withValues(alpha: 0.18),
                                    blurRadius: 30,
                                    offset: const Offset(0, 14),
                                  ),
                                  const BoxShadow(
                                    color: Color(0x0D0F172A),
                                    blurRadius: 8,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: const LutonBrandEmblem(
                                size: 92,
                                radius: 22,
                                elevated: false,
                              ),
                            ),
                            Positioned(
                              right: 8,
                              bottom: 10,
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: LutonColors.accentRed,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: LutonColors.accentRed
                                          .withValues(alpha: 0.35),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.local_hospital_rounded,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 26),

                    // Brand Wordmark & Service Pillars
                    FadeTransition(
                      opacity: _textFade,
                      child: SlideTransition(
                        position: _textSlide,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Luton Hospital Pharmacy',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: LutonColors.inkPrimary,
                                fontSize: 25,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 18,
                                  height: 1.5,
                                  color: LutonColors.accentRed
                                      .withValues(alpha: 0.6),
                                ),
                                const Flexible(
                                  child: Padding(
                                    padding:
                                        EdgeInsets.symmetric(horizontal: 8),
                                    child: Text(
                                      'CHINA CENTRE • NGONG ROAD',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: LutonColors.accentRed,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 18,
                                  height: 1.5,
                                  color: LutonColors.accentRed
                                      .withValues(alpha: 0.6),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            const Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _TrustPill(
                                  icon: Icons.bolt_rounded,
                                  label: 'Bolt Send Nairobi',
                                ),
                                _TrustPill(
                                  icon: Icons.schedule_rounded,
                                  label: 'Open 24/7',
                                ),
                                _TrustPill(
                                  icon: Icons.verified_rounded,
                                  label: '100% Authentic',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    const Spacer(flex: 3),

                    // Slim Animated Emerald Progress Track + Attribution
                    FadeTransition(
                      opacity: _textFade,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 150,
                            child: AnimatedBuilder(
                              animation: _progressAnim,
                              builder: (context, _) {
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: LinearProgressIndicator(
                                    value: _progressAnim.value,
                                    minHeight: 4,
                                    backgroundColor: LutonColors.primaryGreen
                                        .withValues(alpha: 0.14),
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                      LutonColors.primaryGreen,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Fast • Verified • Nairobi Hospital Pharmacy',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: LutonColors.inkSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Developed by Mufti Digital Media',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: LutonColors.inkMuted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrustPill extends StatelessWidget {
  const _TrustPill({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: LutonColors.hairline),
        boxShadow: const [
          BoxShadow(
            color: Color(0x070F172A),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: LutonColors.primaryGreen),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.2,
              fontWeight: FontWeight.w700,
              color: LutonColors.inkPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
