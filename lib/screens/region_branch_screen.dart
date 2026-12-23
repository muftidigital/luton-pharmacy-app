import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme.dart';
import '../providers/app_bootstrap_provider.dart';
import '../widgets/luton_brand_emblem.dart';

class _BranchOption {
  const _BranchOption({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.icon,
  });

  final String id;
  final String title;
  final String subtitle;
  final String badge;
  final IconData icon;
}

class RegionBranchScreen extends ConsumerStatefulWidget {
  const RegionBranchScreen({super.key});

  @override
  ConsumerState<RegionBranchScreen> createState() => _RegionBranchScreenState();
}

class _RegionBranchScreenState extends ConsumerState<RegionBranchScreen> {
  static const List<_BranchOption> _branches = [
    _BranchOption(
      id: 'China Centre, Ngong Road',
      title: 'China Centre, Ngong Road, Nairobi',
      subtitle:
          'Luton Hospital Pharmacy — Single Flagship Branch & Bolt Send Dispatch Origin (PPB ${LutonBrandInfo.licenceNumber}).',
      badge: 'MAIN BRANCH',
      icon: Icons.local_hospital_rounded,
    ),
  ];

  late String _selectedBranch;

  @override
  void initState() {
    super.initState();
    final current = ref.read(appBootstrapProvider).preferredBranch;
    _selectedBranch = _branches.any((b) => b.id == current)
        ? current
        : _branches.first.id;
  }

  Future<void> _confirmAndContinue() async {
    await ref
        .read(appBootstrapProvider.notifier)
        .setPreferredBranch(_selectedBranch);
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LutonColors.canvasGray,
      appBar: AppBar(
        backgroundColor: LutonColors.cardWhite,
        foregroundColor: LutonColors.inkPrimary,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: LutonColors.hairline),
        ),
        title: const Text(
          'Select Pharmacy Branch',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: LutonColors.inkPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const LutonBrandEmblem(size: 46, radius: 12),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Luton Hospital Pharmacy',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: LutonColors.inkPrimary,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Choose your preferred dispensing window or Nairobi delivery hub.',
                              style: TextStyle(
                                fontSize: 12,
                                color: LutonColors.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'REGION & DISPENSING BRANCH',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: LutonColors.inkMuted,
                ),
              ),
              const SizedBox(height: 10),
              ..._branches.map((branch) {
                final selected = branch.id == _selectedBranch;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: selected
                        ? LutonColors.primaryGreenTint
                        : LutonColors.cardWhite,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      onTap: () => setState(() => _selectedBranch = branch.id),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected
                                ? LutonColors.primaryGreen
                                : LutonColors.hairline,
                            width: selected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              selected
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              color: selected
                                  ? LutonColors.primaryGreen
                                  : LutonColors.inkMuted,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          branch.title,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: selected
                                                ? LutonColors.primaryGreenDark
                                                : LutonColors.inkPrimary,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: selected
                                              ? LutonColors.primaryGreen
                                              : LutonColors.canvasGray,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          branch.badge,
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w800,
                                            color: selected
                                                ? Colors.white
                                                : LutonColors.inkSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    branch.subtitle,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      height: 1.4,
                                      color: LutonColors.inkSecondary,
                                    ),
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
              }),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: _confirmAndContinue,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Continue Shopping',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(width: 6),
                      Icon(Icons.arrow_forward_rounded, size: 18),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
