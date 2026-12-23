import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/contact_launcher.dart';
import '../core/theme.dart';
import '../providers/auth_provider.dart';
import '../services/auth_service.dart';
import '../widgets/luton_brand_emblem.dart';

enum _AuthMode { phoneOtp, emailPassword }

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({
    super.key,
    this.redirectTo,
    this.initialRegister = false,
  });

  final String? redirectTo;
  final bool initialRegister;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  late _AuthMode _mode;
  late bool _isRegistering;
  bool _obscurePassword = true;
  bool _otpSent = false;
  String? _normalizedPhone;
  int _resendSeconds = 0;
  Timer? _resendTimer;

  @override
  void initState() {
    super.initState();
    _isRegistering = widget.initialRegister;
    _mode = widget.initialRegister
        ? _AuthMode.emailPassword
        : _AuthMode.phoneOtp;
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phoneController.dispose();
    _otpController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 30);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds -= 1);
      }
    });
  }

  Future<void> _sendOtp() async {
    final normalized =
        MockLutonAuthService.normalizeKenyaPhone(_phoneController.text);
    if (normalized == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Enter a valid Kenyan mobile number (e.g. 712 345 678).',
            ),
          ),
        );
      return;
    }

    final otpMeta = await ref.read(authProvider.notifier).sendOtp(normalized);
    if (!mounted || otpMeta == null) return;

    setState(() {
      _otpSent = true;
      _normalizedPhone = normalized;
    });
    _startResendCooldown();

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('SMS verification code sent to $normalized'),
        ),
      );
  }

  Future<void> _verifyOtp() async {
    if (_normalizedPhone == null) return;
    final ok = await ref.read(authProvider.notifier).verifyOtp(
          normalizedPhone: _normalizedPhone!,
          otpCode: _otpController.text,
        );
    if (!mounted || !ok) return;
    _finishAuth();
  }

  Future<void> _submitEmailAuth() async {
    final notifier = ref.read(authProvider.notifier);
    final ok = _isRegistering
        ? await notifier.registerWithEmail(
            name: _nameController.text,
            email: _emailController.text,
            phone: _phoneController.text,
            password: _passwordController.text,
          )
        : await notifier.signInWithEmail(
            email: _emailController.text,
            password: _passwordController.text,
          );
    if (!mounted || !ok) return;
    _finishAuth();
  }

  void _openForgotPasswordSheet() {
    final resetCtrl = TextEditingController(text: _emailController.text);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LutonColors.cardWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          16,
          18,
          MediaQuery.viewInsetsOf(sheetContext).bottom + 22,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Reset Password',
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Enter your registered email address and we will send password reset instructions.',
              style: TextStyle(fontSize: 12.5, color: LutonColors.inkSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: resetCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email Address',
                prefixIcon: Icon(Icons.email_outlined, size: 20),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'If an account exists for that email, a reset link has been sent.',
                      ),
                    ),
                  );
                },
                child: const Text('Send Reset Link'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _signInWithGoogle() async {
    final ok = await ref.read(authProvider.notifier).signInWithGoogle();
    if (!mounted || !ok) return;
    _finishAuth();
  }

  Future<void> _continueAsGuest() async {
    await ref.read(authProvider.notifier).continueAsGuest();
    if (!mounted) return;
    _finishAuth();
  }

  void _finishAuth() {
    final destination = widget.redirectTo;
    if (destination != null && destination.isNotEmpty) {
      context.go(destination);
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: LutonColors.primaryGreen,
      ),
      child: Scaffold(
        backgroundColor: LutonColors.canvasGray,
        body: SingleChildScrollView(
          child: Column(
            children: [
              // Clean, airy white clinical header (no giant dark-green wall).
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    bottom: BorderSide(color: LutonColors.hairline),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (context.canPop())
                              IconButton(
                                onPressed: () => context.pop(),
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: LutonColors.inkPrimary,
                                ),
                              ),
                            const LutonBrandEmblem(
                              size: 38,
                              radius: 10,
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Luton Hospital Pharmacy',
                                    style: TextStyle(
                                      color: LutonColors.inkPrimary,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    'PPB ${LutonBrandInfo.licenceNumber} • China Centre, Ngong Road',
                                    style: TextStyle(
                                      color: LutonColors.primaryGreenDark,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isRegistering
                                    ? 'Create Patient Account'
                                    : 'Sign In to Your Account',
                                style: const TextStyle(
                                  color: LutonColors.inkPrimary,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                (kIsWeb ||
                                        defaultTargetPlatform !=
                                            TargetPlatform.iOS)
                                    ? 'Use Mobile OTP, Email, or Google to track orders and submit verified prescriptions.'
                                    : 'Use Mobile OTP or Email to track orders and submit verified prescriptions.',
                                style: const TextStyle(
                                  color: LutonColors.inkSecondary,
                                  fontSize: 12,
                                  height: 1.35,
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

              // Main Auth Card.
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                child: Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: LutonColors.hairline),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Mode switcher: Mobile OTP vs Email & Password.
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: LutonColors.canvasGray,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _AuthModeTab(
                                  label: 'Phone OTP',
                                  selected: _mode == _AuthMode.phoneOtp,
                                  onTap: () => setState(
                                    () => _mode = _AuthMode.phoneOtp,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: _AuthModeTab(
                                  label: 'Email & Password',
                                  selected: _mode == _AuthMode.emailPassword,
                                  onTap: () => setState(
                                    () => _mode = _AuthMode.emailPassword,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        if (_mode == _AuthMode.phoneOtp) ...[
                          const Text(
                            'Sign in with Mobile Number',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: LutonColors.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'We will send a 6-digit SMS code to your Kenyan mobile number.',
                            style: TextStyle(
                              fontSize: 12,
                              color: LutonColors.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _phoneController,
                            enabled: !authState.isLoading && !_otpSent,
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[\d\s+]'),
                              ),
                            ],
                            decoration: InputDecoration(
                              labelText: 'Phone Number',
                              hintText: '712 345 678',
                              prefixIcon: Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: LutonColors.primaryGreenTint,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  '+254',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: LutonColors.primaryGreenDark,
                                  ),
                                ),
                              ),
                              prefixIconConstraints: const BoxConstraints(
                                minWidth: 0,
                                minHeight: 0,
                              ),
                              suffixIcon: _otpSent
                                  ? TextButton(
                                      onPressed: () {
                                        _resendTimer?.cancel();
                                        setState(() {
                                          _otpSent = false;
                                          _otpController.clear();
                                          _resendSeconds = 0;
                                        });
                                      },
                                      child: const Text('Change'),
                                    )
                                  : null,
                            ),
                          ),
                          if (_otpSent) ...[
                            const SizedBox(height: 12),
                            TextField(
                              controller: _otpController,
                              enabled: !authState.isLoading,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: const InputDecoration(
                                labelText: '6-Digit Verification Code',
                                hintText: 'Enter 6-digit code',
                                counterText: '',
                                prefixIcon: Icon(
                                  Icons.lock_outline_rounded,
                                  size: 20,
                                ),
                              ),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _resendSeconds > 0
                                      ? 'Resend in ${_resendSeconds}s'
                                      : 'Didn\'t get the code?',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: LutonColors.inkMuted,
                                  ),
                                ),
                                TextButton(
                                  onPressed: _resendSeconds == 0 &&
                                          !authState.isLoading
                                      ? _sendOtp
                                      : null,
                                  child: const Text('Resend OTP'),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: authState.isLoading
                                  ? null
                                  : (_otpSent ? _verifyOtp : _sendOtp),
                              child: authState.isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      _otpSent
                                          ? 'Verify OTP & Sign In'
                                          : 'Send OTP Code',
                                    ),
                            ),
                          ),
                        ] else ...[
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _isRegistering
                                      ? 'Create Patient Account'
                                      : 'Sign in with Email',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => setState(
                                  () => _isRegistering = !_isRegistering,
                                ),
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                child: Text(
                                  _isRegistering ? 'Have account?' : 'Register',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (_isRegistering) ...[
                            TextField(
                              controller: _nameController,
                              decoration: const InputDecoration(
                                labelText: 'Full Name',
                                prefixIcon: Icon(Icons.person_outline, size: 20),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          TextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email Address',
                              hintText: 'patient@example.com',
                              prefixIcon: Icon(Icons.email_outlined, size: 20),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon:
                                  const Icon(Icons.lock_outline_rounded, size: 20),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                          if (!_isRegistering)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _openForgotPasswordSheet,
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                child: const Text(
                                  'Forgot Password?',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: authState.isLoading
                                  ? null
                                  : _submitEmailAuth,
                              child: Text(
                                _isRegistering ? 'Create Account' : 'Sign In',
                              ),
                            ),
                          ),
                        ],

                        if (authState.errorMessage != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: LutonColors.rxBadgeBg,
                              borderRadius: BorderRadius.circular(8),
                              border:
                                  Border.all(color: LutonColors.rxBadgeBorder),
                            ),
                            child: Text(
                              authState.errorMessage!,
                              style: const TextStyle(
                                color: LutonColors.accentRed,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: 18),
                        const Row(
                          children: [
                            Expanded(child: Divider()),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12),
                              child: Text(
                                'OR',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: LutonColors.inkMuted,
                                ),
                              ),
                            ),
                            Expanded(child: Divider()),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Continue with Google (hidden on iOS to comply with Apple Guideline 4.8).
                        if (kIsWeb ||
                            defaultTargetPlatform != TargetPlatform.iOS) ...[
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: authState.isLoading
                                  ? null
                                  : _signInWithGoogle,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: LutonColors.inkPrimary,
                                side: const BorderSide(
                                  color: LutonColors.hairline,
                                  width: 1.2,
                                ),
                                backgroundColor: LutonColors.cardWhite,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 22,
                                    height: 22,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: LutonColors.accentRedTint,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      'G',
                                      style: TextStyle(
                                        color: LutonColors.accentRed,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const Flexible(
                                    child: Text(
                                      'Continue with Google',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],

                        // Continue as Guest.
                        SizedBox(
                          width: double.infinity,
                          child: TextButton(
                            onPressed: authState.isLoading
                                ? null
                                : _continueAsGuest,
                            style: TextButton.styleFrom(
                              foregroundColor: LutonColors.primaryGreenDark,
                            ),
                            child: const Text(
                              'Continue as Guest',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Center(
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 6,
                            runSpacing: 2,
                            children: [
                              const Text(
                                'By continuing, you agree to our',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: LutonColors.inkMuted,
                                ),
                              ),
                              InkWell(
                                onTap: () => ContactLauncher.openWebUrl(
                                  context,
                                  LutonBrandInfo.termsUrl,
                                ),
                                child: const Text(
                                  'Terms',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: LutonColors.primaryGreen,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () => ContactLauncher.openWebUrl(
                                  context,
                                  LutonBrandInfo.privacyPolicyUrl,
                                ),
                                child: const Text(
                                  'Privacy Policy',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: LutonColors.primaryGreen,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () => ContactLauncher.openWebUrl(
                                  context,
                                  LutonBrandInfo.cookiePolicyUrl,
                                ),
                                child: const Text(
                                  'Cookies',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: LutonColors.primaryGreen,
                                    decoration: TextDecoration.underline,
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
              ),

              // WhatsApp Pharmacist Support Action Tile.
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: Card(
                  child: ListTile(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: LutonColors.primaryGreenTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.support_agent_rounded,
                        color: LutonColors.primaryGreen,
                      ),
                    ),
                    title: const Text(
                      'WhatsApp Pharmacist Support',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Chat with our pharmacy team on ${LutonBrandInfo.whatsappDisplay}',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => ContactLauncher.openWhatsApp(
                      context,
                      message:
                          'Hello Luton Hospital Pharmacy, I need help signing in or uploading my prescription.',
                    ),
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

class _AuthModeTab extends StatelessWidget {
  const _AuthModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? LutonColors.cardWhite : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x0F000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected
                ? LutonColors.primaryGreenDark
                : LutonColors.inkSecondary,
          ),
        ),
      ),
    );
  }
}
