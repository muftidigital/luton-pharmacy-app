import 'package:flutter/material.dart';

import '../core/contact_launcher.dart';
import '../core/theme.dart';
import 'luton_brand_emblem.dart';

class LutonFooter extends StatelessWidget {
  const LutonFooter({
    super.key,
    required this.onNavigateToTab,
    required this.onAskAiPharmacist,
  });

  final ValueChanged<int> onNavigateToTab;
  final VoidCallback onAskAiPharmacist;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Clinical trust assurance cards.
        const Padding(
          padding: EdgeInsets.fromLTRB(14, 4, 14, 12),
          child: Row(
            children: [
              Expanded(
                child: _TrustBadge(
                  icon: Icons.verified_rounded,
                  title: '100% Genuine',
                  subtitle: 'Hospital stock',
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _TrustBadge(
                  icon: Icons.medical_services_rounded,
                  title: 'PPB Licensed',
                  subtitle: LutonBrandInfo.licenceNumber,
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _TrustBadge(
                  icon: Icons.local_shipping_rounded,
                  title: 'Fast Delivery',
                  subtitle: 'Across Nairobi',
                ),
              ),
            ],
          ),
        ),

        // Deep emerald branded footer matching pharmacy.lutonhospital.co.ke.
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 24),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                LutonColors.emeraldDeep,
                LutonColors.primaryGreenDark,
                LutonColors.primaryGreen,
              ],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Brand header lockup.
              const Row(
                children: [
                  LutonBrandEmblem(size: 40, radius: 10),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          LutonBrandInfo.brandName,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Medicines, vitamins, supplements & healthcare essentials',
                          style: TextStyle(
                            color: Color(0xFFD1FAE5),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Official Pharmacy Premises Licence Card (matching website footer).
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 46,
                      decoration: BoxDecoration(
                        color: LutonColors.accentRed,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.verified_user_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          SizedBox(height: 2),
                          Text(
                            'LUTON',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 7.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PREMISES LICENCE',
                            style: TextStyle(
                              color: LutonColors.inkMuted,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                            ),
                          ),
                          SizedBox(height: 1),
                          Text(
                            LutonBrandInfo.licenceNumber,
                            style: TextStyle(
                              color: LutonColors.inkPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${LutonBrandInfo.ppbCode} • Verified with PPB Register',
                            style: TextStyle(
                              color: LutonColors.primaryGreen,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.qr_code_2_rounded,
                      size: 36,
                      color: LutonColors.inkPrimary,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Quick navigation links.
              const Text(
                'QUICK LINKS',
                style: TextStyle(
                  color: Color(0xFFA7F3D0),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _FooterLinkChip(
                    label: 'Categories',
                    onTap: () => onNavigateToTab(1),
                  ),
                  _FooterLinkChip(
                    label: 'Upload Rx',
                    onTap: () => onNavigateToTab(2),
                  ),
                  _FooterLinkChip(
                    label: 'Track Orders',
                    onTap: () => onNavigateToTab(3),
                  ),
                  _FooterLinkChip(
                    label: 'Account',
                    onTap: () => onNavigateToTab(4),
                  ),
                  _FooterLinkChip(
                    label: 'WhatsApp Pharmacy',
                    onTap: () => ContactLauncher.openWhatsApp(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Real verified contact details matching website.
              const _FooterInfoRow(
                icon: Icons.location_on_outlined,
                text: LutonBrandInfo.address,
              ),
              const SizedBox(height: 6),
              const _FooterInfoRow(
                icon: Icons.phone_outlined,
                text: '${LutonBrandInfo.helpline} • 24/7 Pharmacy Support',
              ),
              const SizedBox(height: 6),
              const _FooterInfoRow(
                icon: Icons.email_outlined,
                text: LutonBrandInfo.email,
              ),
              const SizedBox(height: 14),
              Divider(
                color: Colors.white.withValues(alpha: 0.16),
                height: 1,
              ),
              const SizedBox(height: 10),
              Text(
                '© ${DateTime.now().year} ${LutonBrandInfo.brandName}. All rights reserved.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Text(
                    'Developed by ',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Text(
                    'Mufti Digital Media',
                    style: TextStyle(
                      color: Color(0xFFA7F3D0),
                      fontSize: 11.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TrustBadge extends StatelessWidget {
  const _TrustBadge({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: LutonColors.cardWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: LutonColors.hairline),
      ),
      child: Column(
        children: [
          Icon(icon, size: 19, color: LutonColors.primaryGreen),
          const SizedBox(height: 4),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.8,
              fontWeight: FontWeight.w800,
              color: LutonColors.inkPrimary,
            ),
          ),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9.5,
              color: LutonColors.inkMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _FooterLinkChip extends StatelessWidget {
  const _FooterLinkChip({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.13),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.2,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _FooterInfoRow extends StatelessWidget {
  const _FooterInfoRow({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 14.5,
          color: const Color(0xFFA7F3D0),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
