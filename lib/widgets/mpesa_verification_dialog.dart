import 'dart:async';

import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../repositories/order_repository.dart';

enum MpesaOutcomeStatus { paid, cancelled, failed, timeout }

class MpesaVerificationOutcome {
  const MpesaVerificationOutcome({
    required this.status,
    required this.message,
    this.mpesaReceiptNumber,
    this.retryRequested = false,
  });

  final MpesaOutcomeStatus status;
  final String message;
  final String? mpesaReceiptNumber;
  final bool retryRequested;

  bool get isPaid => status == MpesaOutcomeStatus.paid;
}

/// Modal dialog that waits for real Safaricom M-Pesa STK PIN confirmation by
/// polling `GET /api/v1/orders/{orderNumber}/payment-status`.
/// Never marks an order paid until Daraja confirms it.
class MpesaVerificationDialog extends StatefulWidget {
  const MpesaVerificationDialog({
    super.key,
    required this.orderNumber,
    required this.amount,
    required this.phoneNumber,
    required this.initialMessage,
    required this.checkStatus,
  });

  final String orderNumber;
  final double amount;
  final String phoneNumber;
  final String initialMessage;
  final Future<PaymentPollResult> Function() checkStatus;

  static Future<MpesaVerificationOutcome?> show(
    BuildContext context, {
    required String orderNumber,
    required double amount,
    required String phoneNumber,
    required String initialMessage,
    required Future<PaymentPollResult> Function() checkStatus,
  }) {
    return showDialog<MpesaVerificationOutcome>(
      context: context,
      barrierDismissible: false,
      builder: (_) => MpesaVerificationDialog(
        orderNumber: orderNumber,
        amount: amount,
        phoneNumber: phoneNumber,
        initialMessage: initialMessage,
        checkStatus: checkStatus,
      ),
    );
  }

  @override
  State<MpesaVerificationDialog> createState() =>
      _MpesaVerificationDialogState();
}

class _MpesaVerificationDialogState extends State<MpesaVerificationDialog> {
  static const int _maxSeconds = 75;

  Timer? _countdownTimer;
  Timer? _pollTimer;
  int _secondsLeft = _maxSeconds;
  bool _checkingNow = false;
  MpesaOutcomeStatus? _terminalStatus;
  String _statusMessage = '';
  String? _receipt;

  @override
  void initState() {
    super.initState();
    _statusMessage = widget.initialMessage;

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _terminalStatus != null) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        _pollTimer?.cancel();
        setState(() {
          _secondsLeft = 0;
          _terminalStatus = MpesaOutcomeStatus.timeout;
          _statusMessage =
              'No M-Pesa PIN confirmation received yet. You can retry payment or complete it later from your Account.';
        });
      } else {
        setState(() => _secondsLeft--);
      }
    });

    // Wait 4 seconds for customer to receive the prompt, then poll every 3s.
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_secondsLeft <= _maxSeconds - 3) {
        _pollOnce();
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _pollOnce({bool manual = false}) async {
    if (!mounted || _terminalStatus != null || _checkingNow) return;
    setState(() => _checkingNow = true);

    final result = await widget.checkStatus();
    if (!mounted || _terminalStatus != null) return;

    if (result.paid) {
      _countdownTimer?.cancel();
      _pollTimer?.cancel();
      setState(() {
        _checkingNow = false;
        _terminalStatus = MpesaOutcomeStatus.paid;
        _receipt = result.mpesaReceiptNumber;
        _statusMessage = result.message;
      });
      await Future<void>.delayed(const Duration(milliseconds: 650));
      if (!mounted) return;
      Navigator.of(context).pop(
        MpesaVerificationOutcome(
          status: MpesaOutcomeStatus.paid,
          message: result.message,
          mpesaReceiptNumber: result.mpesaReceiptNumber,
        ),
      );
      return;
    }

    if (result.cancelled || result.failed) {
      _countdownTimer?.cancel();
      _pollTimer?.cancel();
      setState(() {
        _checkingNow = false;
        _terminalStatus = result.cancelled
            ? MpesaOutcomeStatus.cancelled
            : MpesaOutcomeStatus.failed;
        _statusMessage = result.message;
      });
      return;
    }

    setState(() {
      _checkingNow = false;
      if (manual) {
        _statusMessage = result.message;
      }
    });
  }

  void _cancelWaiting() {
    _countdownTimer?.cancel();
    _pollTimer?.cancel();
    Navigator.of(context).pop(
      const MpesaVerificationOutcome(
        status: MpesaOutcomeStatus.cancelled,
        message: 'Payment cancelled. Your cart items are still saved.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWaiting = _terminalStatus == null;
    final isPaid = _terminalStatus == MpesaOutcomeStatus.paid;
    final isCancelled = _terminalStatus == MpesaOutcomeStatus.cancelled;

    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Status icon header
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: isPaid
                      ? LutonColors.primaryGreenTint
                      : (isWaiting
                          ? const Color(0xFFF1F5F9)
                          : const Color(0xFFFEF2F2)),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: isWaiting
                      ? const SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.8,
                            color: LutonColors.primaryGreen,
                          ),
                        )
                      : Icon(
                          isPaid
                              ? Icons.check_circle_rounded
                              : Icons.cancel_outlined,
                          size: 34,
                          color: isPaid
                              ? LutonColors.primaryGreen
                              : LutonColors.accentRed,
                        ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isPaid
                    ? 'Payment Confirmed!'
                    : (isWaiting
                        ? 'Enter Your M-Pesa PIN'
                        : (isCancelled
                            ? 'Payment Cancelled'
                            : 'Payment Not Completed')),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: LutonColors.inkPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _statusMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: LutonColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: LutonColors.hairline),
                ),
                child: Column(
                  children: [
                    _RowInfo('Order Ref', widget.orderNumber),
                    const SizedBox(height: 4),
                    _RowInfo('M-Pesa Phone', widget.phoneNumber),
                    const SizedBox(height: 4),
                    _RowInfo('Amount', formatKsh(widget.amount), bold: true),
                    if (_receipt != null && _receipt!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      _RowInfo('M-Pesa Ref', _receipt!),
                    ],
                  ],
                ),
              ),
              if (isWaiting) ...[
                const SizedBox(height: 12),
                Text(
                  'Checking automatically • ${_secondsLeft}s remaining',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: LutonColors.inkMuted,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: FilledButton(
                    onPressed: _checkingNow ? null : () => _pollOnce(manual: true),
                    child: Text(
                      _checkingNow
                          ? 'Checking M-Pesa...'
                          : 'I\'ve Entered PIN — Verify Now',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: TextButton(
                    onPressed: _cancelWaiting,
                    style: TextButton.styleFrom(
                      foregroundColor: LutonColors.accentRed,
                    ),
                    child: const Text(
                      'Cancel Payment',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ] else if (!isPaid) ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(
                      MpesaVerificationOutcome(
                        status: _terminalStatus!,
                        message: _statusMessage,
                        retryRequested: true,
                      ),
                    ),
                    child: const Text('Retry M-Pesa Payment'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(
                      MpesaVerificationOutcome(
                        status: _terminalStatus!,
                        message: _statusMessage,
                        retryRequested: false,
                      ),
                    ),
                    child: const Text('Complete Later'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RowInfo extends StatelessWidget {
  const _RowInfo(this.label, this.value, {this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11.8, color: LutonColors.inkMuted),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.2,
            fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
            color: bold ? LutonColors.accentRed : LutonColors.inkPrimary,
          ),
        ),
      ],
    );
  }
}
