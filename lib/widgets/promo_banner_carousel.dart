import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme.dart';

class PromoBannerData {
  const PromoBannerData({
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.primaryCta,
    required this.secondaryCta,
    required this.gradientColors,
    required this.ctaColor,
    required this.icon,
    this.actionKey,
  });

  final String tag;
  final String title;
  final String subtitle;
  final String primaryCta;
  final String secondaryCta;
  final List<Color> gradientColors;
  final Color ctaColor;
  final IconData icon;
  final String? actionKey;
}

class PromoBannerCarousel extends StatefulWidget {
  const PromoBannerCarousel({
    super.key,
    required this.onBannerTap,
    this.autoPlayInterval = const Duration(seconds: 5),
  });

  final ValueChanged<String?> onBannerTap;
  final Duration autoPlayInterval;

  @override
  State<PromoBannerCarousel> createState() => _PromoBannerCarouselState();
}

class _PromoBannerCarouselState extends State<PromoBannerCarousel> {
  final PageController _controller = PageController(viewportFraction: 0.92);
  Timer? _autoPlayTimer;
  int _activeIndex = 0;
  bool _isUserInteracting = false;

  static const List<PromoBannerData> _banners = [
    PromoBannerData(
      tag: 'BOLT SEND • CHINA CENTRE, NGONG RD',
      title: 'Genuine Medicines\nDelivered to Your Door',
      subtitle: 'Live Bolt Send Nairobi fares or Free 15-min Counter Pickup.',
      primaryCta: 'Shop Top Deals',
      secondaryCta: '24/7 Open',
      gradientColors: [Color(0xFF064E3B), LutonColors.primaryGreen],
      ctaColor: LutonColors.accentRed,
      icon: Icons.local_shipping_rounded,
      actionKey: 'offers',
    ),
    PromoBannerData(
      tag: '5–10 MIN PHARMACIST REVIEW',
      title: 'Upload Prescription &\nOrder in Seconds',
      subtitle: 'Licensed PPB pharmacists review & pack your Rx safely.',
      primaryCta: 'Upload Rx Now',
      secondaryCta: 'PPB Verified',
      gradientColors: [Color(0xFF7F1D1D), Color(0xFFDC2626)],
      ctaColor: Color(0xFF0F172A),
      icon: Icons.document_scanner_rounded,
      actionKey: 'upload_rx',
    ),
    PromoBannerData(
      tag: 'HOME DIAGNOSTICS & DEVICES',
      title: 'BP Monitors, Glucometers\n& Care Essentials',
      subtitle: 'Hospital-grade monitoring devices verified in stock today.',
      primaryCta: 'Browse Devices',
      secondaryCta: 'In Stock',
      gradientColors: [Color(0xFF0F172A), Color(0xFF0F766E)],
      ctaColor: LutonColors.primaryGreen,
      icon: Icons.monitor_heart_rounded,
      actionKey: 'Devices',
    ),
    PromoBannerData(
      tag: 'DAILY WELLNESS SAVINGS',
      title: 'Vitamins, Supplements\n& Family Immunity',
      subtitle: '100% authentic hospital stock • Pay safely with M-Pesa STK.',
      primaryCta: 'Explore Offers',
      secondaryCta: 'Save Now',
      gradientColors: [Color(0xFF065F46), Color(0xFF15803D)],
      ctaColor: LutonColors.accentRed,
      icon: Icons.wb_sunny_rounded,
      actionKey: 'Vitamins',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _startAutoPlay();
  }

  void _startAutoPlay() {
    _autoPlayTimer?.cancel();
    _autoPlayTimer = Timer.periodic(widget.autoPlayInterval, (_) {
      if (!mounted || _isUserInteracting || !_controller.hasClients) return;
      final nextIndex = (_activeIndex + 1) % _banners.length;
      _controller.animateToPage(
        nextIndex,
        duration: const Duration(milliseconds: 480),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  void _goToPage(int index) {
    if (!_controller.hasClients) return;
    final target = (index + _banners.length) % _banners.length;
    _controller.animateToPage(
      target,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
    _startAutoPlay();
  }

  @override
  void dispose() {
    _autoPlayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Column(
        children: [
          SizedBox(
            height: 168,
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification is ScrollStartNotification &&
                    notification.dragDetails != null) {
                  _isUserInteracting = true;
                } else if (notification is ScrollEndNotification) {
                  _isUserInteracting = false;
                }
                return false;
              },
              child: PageView.builder(
                controller: _controller,
                itemCount: _banners.length,
                onPageChanged: (index) => setState(() => _activeIndex = index),
                itemBuilder: (context, index) {
                  final banner = _banners[index];
                  final isCurrent = index == _activeIndex;
                  return AnimatedScale(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    scale: isCurrent ? 1.0 : 0.96,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: _EditorialBannerCard(
                        data: banner,
                        onTap: () => widget.onBannerTap(banner.actionKey),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_banners.length, (index) {
              final isActive = index == _activeIndex;
              return GestureDetector(
                onTap: () => _goToPage(index),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  height: 5.5,
                  width: isActive ? 22 : 5.5,
                  decoration: BoxDecoration(
                    color: isActive
                        ? LutonColors.primaryGreen
                        : LutonColors.inkMuted.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _EditorialBannerCard extends StatelessWidget {
  const _EditorialBannerCard({
    required this.data,
    required this.onTap,
  });

  final PromoBannerData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: data.gradientColors.first.withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: data.gradientColors,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Stack(
              children: [
                // Architectural ambient circles
                Positioned(
                  right: -24,
                  top: -28,
                  child: Container(
                    width: 138,
                    height: 138,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                ),
                Positioned(
                  right: 16,
                  bottom: -24,
                  child: Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                ),
                // Decorative frosted emblem badge on right
                Positioned(
                  right: 14,
                  top: 34,
                  child: Container(
                    width: 66,
                    height: 66,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Icon(
                      data.icon,
                      size: 34,
                      color: Colors.white.withValues(alpha: 0.92),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 13, 92, 13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.17),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Text(
                          data.tag,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8.8,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        data.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          height: 1.15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        data.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 5.5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  data.primaryCta,
                                  style: TextStyle(
                                    color: data.gradientColors.first,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 13,
                                  color: data.gradientColors.first,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              data.secondaryCta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.88),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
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
