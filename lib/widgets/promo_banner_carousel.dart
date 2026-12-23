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
    this.autoPlayInterval = const Duration(seconds: 4),
  });

  final ValueChanged<String?> onBannerTap;
  final Duration autoPlayInterval;

  @override
  State<PromoBannerCarousel> createState() => _PromoBannerCarouselState();
}

class _PromoBannerCarouselState extends State<PromoBannerCarousel> {
  final PageController _controller = PageController(viewportFraction: 0.93);
  Timer? _autoPlayTimer;
  int _activeIndex = 0;
  bool _isUserInteracting = false;

  static const List<PromoBannerData> _banners = [
    PromoBannerData(
      tag: 'LUTON HOSPITAL PHARMACY',
      title: 'Genuine Medicines &\nPersonal Care Delivered',
      subtitle: 'PPB-licensed dispensing with express Nairobi delivery.',
      primaryCta: 'Shop Personal Care',
      secondaryCta: 'Explore',
      gradientColors: [LutonColors.emeraldDeep, LutonColors.primaryGreen],
      ctaColor: LutonColors.accentRed,
      icon: Icons.medical_services_rounded,
      actionKey: 'offers',
    ),
    PromoBannerData(
      tag: 'FAST RX VERIFICATION',
      title: 'Upload Prescription &\nCollect in 15 Mins',
      subtitle: 'Reviewed by licensed Luton pharmacists 24/7.',
      primaryCta: 'Upload RX Now',
      secondaryCta: '15 Min Pickup',
      gradientColors: [Color(0xFF0A3A24), Color(0xFF15803D)],
      ctaColor: LutonColors.accentRed,
      icon: Icons.document_scanner_rounded,
      actionKey: 'upload_rx',
    ),
    PromoBannerData(
      tag: 'UPGRADE YOUR CARE',
      title: 'Home Diagnostics &\nMedical Devices',
      subtitle: 'BP monitors, glucometers & thermometers for less.',
      primaryCta: 'Browse Devices',
      secondaryCta: 'In Stock',
      gradientColors: [Color(0xFF0F2937), Color(0xFF0B4F2C)],
      ctaColor: LutonColors.accentRed,
      icon: Icons.monitor_heart_rounded,
      actionKey: 'Devices',
    ),
    PromoBannerData(
      tag: 'DAILY WELLNESS DEALS',
      title: 'Save up to 25% on\nVitamins & Immunity',
      subtitle: '100% authentic hospital stock • Free delivery above KES 2,500.',
      primaryCta: 'Shop Deals',
      secondaryCta: 'Verified',
      gradientColors: [Color(0xFF7F1D1D), LutonColors.accentRed],
      ctaColor: LutonColors.primaryGreenDark,
      icon: Icons.local_offer_rounded,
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
        duration: const Duration(milliseconds: 440),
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
    return Column(
      children: [
        SizedBox(
          height: 162,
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
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: _EditorialBannerCard(
                    data: banner,
                    onTap: () => widget.onBannerTap(banner.actionKey),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_banners.length, (index) {
            final isActive = index == _activeIndex;
            return GestureDetector(
              onTap: () => _goToPage(index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                height: 6,
                width: isActive ? 24 : 6,
                decoration: BoxDecoration(
                  color: isActive
                      ? LutonColors.primaryGreen
                      : LutonColors.inkMuted.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            );
          }),
        ),
      ],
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
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: data.gradientColors.first.withValues(alpha: 0.24),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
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
              borderRadius: BorderRadius.circular(16),
            ),
            child: Stack(
              children: [
                // Subtle editorial rings.
                Positioned(
                  right: -28,
                  top: -32,
                  child: Container(
                    width: 132,
                    height: 132,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.07),
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  bottom: -10,
                  child: Icon(
                    data.icon,
                    size: 98,
                    color: Colors.white.withValues(alpha: 0.13),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Text(
                          data.tag,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.2,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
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
                          fontSize: 17.5,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        data.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.86),
                          fontSize: 11.2,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: data.ctaColor,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      data.primaryCta,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.28),
                                ),
                              ),
                              child: Text(
                                data.secondaryCta,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.8,
                                  fontWeight: FontWeight.w700,
                                ),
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
