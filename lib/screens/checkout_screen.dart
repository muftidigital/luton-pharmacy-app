import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/delivery_address.dart';
import '../models/delivery_quote.dart';
import '../models/pharmacy_order.dart';
import '../providers/addresses_provider.dart';
import '../providers/app_bootstrap_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/orders_provider.dart';
import '../providers/prescriptions_provider.dart';
import '../repositories/order_repository.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import '../widgets/map_location_picker_sheet.dart';
import '../widgets/mpesa_verification_dialog.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  FulfilmentType _fulfilment = FulfilmentType.counterPickup;
  PaymentMethod _paymentMethod = PaymentMethod.mpesaStk;
  String? _selectedAddressId;
  String? _selectedBoltCategory;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _mpesaPhoneController = TextEditingController();
  bool _isProcessingStk = false;
  bool _isLoadingQuote = false;
  bool _isDetectingGps = false;
  DeliveryQuote? _activeQuote;
  String? _quoteError;
  String? _stkStatusMessage;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).user;
    if (user.isSignedIn && user.name.trim().isNotEmpty) {
      _nameController.text = user.name.trim();
    }
    if (user.email != null && user.email!.trim().isNotEmpty) {
      _emailController.text = user.email!.trim();
    }
    final userPhone = user.phone;
    if (userPhone != null && userPhone.isNotEmpty) {
      _mpesaPhoneController.text = userPhone.replaceFirst('+254', '');
    }

    // Automatically respect the customer's GPS delivery location / pickup preference from Home.
    final bootstrap = ref.read(appBootstrapProvider);
    final defaultAddr = ref.read(defaultAddressProvider);
    if (bootstrap.deliveryPreference == 'delivery' ||
        (bootstrap.deliveryPreference != 'pickup' &&
            defaultAddr != null &&
            defaultAddr.hasCoordinates)) {
      _fulfilment = FulfilmentType.riderDelivery;
      _selectedAddressId = defaultAddr?.id;
    } else {
      _fulfilment = FulfilmentType.counterPickup;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshDeliveryQuote();
    });
  }

  Future<void> _refreshDeliveryQuote({String? boltCategory}) async {
    if (boltCategory != null) {
      _selectedBoltCategory = boltCategory;
    }
    setState(() {
      _isLoadingQuote = true;
      _quoteError = null;
    });
    final subtotal = ref.read(cartTotalProvider);
    final addresses = ref.read(addressesProvider);
    DeliveryAddress? selectedAddress;
    if (addresses.isNotEmpty) {
      selectedAddress = addresses.firstWhere(
        (a) => a.id == _selectedAddressId,
        orElse: () => ref.read(defaultAddressProvider) ?? addresses.first,
      );
    }

    if (_fulfilment == FulfilmentType.riderDelivery &&
        (selectedAddress == null || !selectedAddress.hasCoordinates)) {
      if (mounted) {
        setState(() {
          _activeQuote = null;
          _quoteError =
              'Choose your location on the map to get live Bolt Send delivery prices.';
          _isLoadingQuote = false;
        });
      }
      return;
    }

    try {
      final quote = await ref.read(ordersProvider.notifier).fetchDeliveryQuote(
            fulfilmentType: _fulfilment,
            subtotal: subtotal,
            address: selectedAddress,
            boltCategory: _selectedBoltCategory,
          );
      if (mounted) {
        setState(() {
          _activeQuote = quote;
          _selectedBoltCategory = quote.boltCategory ?? _selectedBoltCategory;
          _quoteError = null;
          _isLoadingQuote = false;
        });
      }
    } on FormatException catch (e) {
      if (mounted) {
        setState(() {
          _activeQuote = null;
          _quoteError = e.message;
          _isLoadingQuote = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _activeQuote = null;
          _quoteError =
              'Live Bolt Send quote unavailable. Retry or select counter pickup.';
          _isLoadingQuote = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _mpesaPhoneController.dispose();
    super.dispose();
  }

  Future<void> _pickLocationFromMap({DeliveryAddress? existing}) async {
    final picked = await MapLocationPickerScreen.show(
      context,
      initialLatitude: existing?.latitude,
      initialLongitude: existing?.longitude,
      initialAddressLabel: existing?.estate,
    );
    if (picked == null || !mounted) return;

    final user = ref.read(authProvider).user;
    final phoneInput = _mpesaPhoneController.text.trim();
    final contactPhone = existing?.phone ??
        user.phone ??
        (phoneInput.isNotEmpty ? '+254$phoneInput' : '');

    final address = DeliveryAddress(
      id: existing?.id ?? 'addr-${DateTime.now().millisecondsSinceEpoch}',
      label: existing?.label ?? picked.area,
      recipientName: existing?.recipientName ??
          (user.isSignedIn ? user.name : 'Customer'),
      phone: contactPhone,
      estate: picked.addressLabel,
      landmark: existing?.landmark ??
          '${picked.distanceKm.toStringAsFixed(1)} km from Luton Pharmacy',
      county: picked.county,
      town: picked.town,
      area: picked.area,
      city: picked.town,
      latitude: picked.latitude,
      longitude: picked.longitude,
      isDefault: true,
    );

    if (existing == null) {
      ref.read(addressesProvider.notifier).addAddress(address);
    } else {
      ref.read(addressesProvider.notifier).updateAddress(address);
    }

    setState(() => _selectedAddressId = address.id);
    await _refreshDeliveryQuote();
  }

  Future<void> _useCurrentGpsLocation() async {
    if (_isDetectingGps) return;
    setState(() => _isDetectingGps = true);
    try {
      final picked = await MapLocationPickerScreen.detectCurrentLocation();
      if (!mounted) return;
      final user = ref.read(authProvider).user;
      final phoneInput = _mpesaPhoneController.text.trim();
      final contactPhone =
          user.phone ?? (phoneInput.isNotEmpty ? '+254$phoneInput' : '');

      final address = DeliveryAddress(
        id: 'gps-${DateTime.now().millisecondsSinceEpoch}',
        label: 'My Location (${picked.area})',
        recipientName: _nameController.text.trim().isNotEmpty
            ? _nameController.text.trim()
            : (user.isSignedIn ? user.name : 'Customer'),
        phone: contactPhone,
        estate: picked.addressLabel,
        landmark:
            '${picked.distanceKm.toStringAsFixed(1)} km from Luton Pharmacy',
        county: picked.county,
        town: picked.town,
        area: picked.area,
        city: picked.town,
        latitude: picked.latitude,
        longitude: picked.longitude,
        isDefault: true,
      );

      ref.read(addressesProvider.notifier).addAddress(address);
      setState(() {
        _selectedAddressId = address.id;
        _isDetectingGps = false;
      });
      await _refreshDeliveryQuote();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Delivering to: ${picked.addressLabel}')),
        );
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() => _isDetectingGps = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _isDetectingGps = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Could not detect GPS location. Try Search / Map instead.',
            ),
          ),
        );
    }
  }

  void _openAddEditAddressSheet({DeliveryAddress? existing}) {
    final user = ref.read(authProvider).user;
    final labelCtrl = TextEditingController(text: existing?.label ?? '');
    final nameCtrl = TextEditingController(
      text: existing?.recipientName ?? (user.isSignedIn ? user.name : ''),
    );
    final phoneCtrl = TextEditingController(
      text: existing?.phone ?? (user.phone ?? ''),
    );
    final estateCtrl = TextEditingController(text: existing?.estate ?? '');
    final landmarkCtrl = TextEditingController(text: existing?.landmark ?? '');
    double? pinnedLat = existing?.latitude;
    double? pinnedLng = existing?.longitude;
    String pinnedArea = existing?.area ?? '';
    String pinnedTown = existing?.town ?? 'Nairobi';
    String pinnedCounty = existing?.county ?? 'Nairobi';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LutonColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                MediaQuery.viewInsetsOf(sheetContext).bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      existing == null ? 'Add Delivery Address' : 'Edit Address',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await MapLocationPickerScreen.show(
                            sheetContext,
                            initialLatitude: pinnedLat,
                            initialLongitude: pinnedLng,
                            initialAddressLabel: estateCtrl.text,
                          );
                          if (picked == null) return;
                          setSheetState(() {
                            pinnedLat = picked.latitude;
                            pinnedLng = picked.longitude;
                            pinnedArea = picked.area;
                            pinnedTown = picked.town;
                            pinnedCounty = picked.county;
                            estateCtrl.text = picked.addressLabel;
                            if (labelCtrl.text.trim().isEmpty) {
                              labelCtrl.text = picked.area;
                            }
                          });
                        },
                        icon: const Icon(Icons.map_outlined, size: 18),
                        label: Text(
                          pinnedLat != null && pinnedLng != null
                              ? 'Map Pin Set (${pinnedLat!.toStringAsFixed(4)}, ${pinnedLng!.toStringAsFixed(4)}) • Change'
                              : 'Pick Location on Map',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: labelCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Label (e.g. Home, Office)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'Recipient Name'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Recipient Phone Number',
                        hintText: '07XX XXX XXX',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: estateCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Estate / Road / Street',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: landmarkCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nearest Landmark / Gate / Apartment',
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: FilledButton(
                        onPressed: () {
                          final estate = estateCtrl.text.trim();
                          if (estate.isEmpty) return;
                          final address = DeliveryAddress(
                            id: existing?.id ??
                                'addr-${DateTime.now().millisecondsSinceEpoch}',
                            label: labelCtrl.text.trim().isEmpty
                                ? (pinnedArea.isNotEmpty ? pinnedArea : estate)
                                : labelCtrl.text.trim(),
                            recipientName: nameCtrl.text.trim().isEmpty
                                ? 'Customer'
                                : nameCtrl.text.trim(),
                            phone: phoneCtrl.text.trim(),
                            estate: estate,
                            landmark: landmarkCtrl.text.trim(),
                            county: pinnedCounty,
                            town: pinnedTown,
                            area: pinnedArea.isNotEmpty ? pinnedArea : estate,
                            city: pinnedTown,
                            latitude: pinnedLat,
                            longitude: pinnedLng,
                            isDefault: true,
                          );
                          if (existing == null) {
                            ref.read(addressesProvider.notifier).addAddress(address);
                          } else {
                            ref
                                .read(addressesProvider.notifier)
                                .updateAddress(address);
                          }
                          setState(() => _selectedAddressId = address.id);
                          Navigator.of(sheetContext).pop();
                          _refreshDeliveryQuote();
                        },
                        child: const Text('Save Address'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _placeOrder() async {
    final items = ref.read(cartProvider);
    final needsRx = ref.read(needsPrescriptionProvider);
    if (items.isEmpty) {
      context.go('/cart');
      return;
    }

    // Hard compliance lock for Rx items without a prescription.
    if (needsRx) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Compliance Lock: Please attach a prescription for Rx items before placing order.',
            ),
          ),
        );
      return;
    }

    final customerName = _nameController.text.trim();
    if (customerName.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Please enter your full name to continue.'),
          ),
        );
      return;
    }

    final addresses = ref.read(addressesProvider);
    DeliveryAddress? selectedAddress;
    if (_fulfilment == FulfilmentType.riderDelivery) {
      if (addresses.isEmpty) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Please choose your delivery location on the map.'),
            ),
          );
        return;
      }
      selectedAddress = addresses.firstWhere(
        (a) => a.id == _selectedAddressId,
        orElse: () => addresses.first,
      );
    }

    String? normalizedMpesaPhone;

    if (_paymentMethod == PaymentMethod.mpesaStk) {
      normalizedMpesaPhone =
          MockLutonAuthService.normalizeKenyaPhone(_mpesaPhoneController.text);
      if (normalizedMpesaPhone == null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Enter a valid Safaricom/Kenya +254 phone number for M-Pesa STK Push.',
              ),
            ),
          );
        return;
      }

      setState(() {
        _isProcessingStk = true;
        _stkStatusMessage =
            'Submitting order & initiating M-Pesa STK prompt to $normalizedMpesaPhone...';
      });
    } else {
      setState(() {
        _isProcessingStk = true;
        _stkStatusMessage = 'Submitting order to Luton Hospital Pharmacy...';
      });
    }

    final subtotal = ref.read(cartTotalProvider);
    final promoDiscount = ref.read(cartPromoDiscountProvider);
    final activeVoucher = ref.read(promoVoucherProvider);
    if (_fulfilment == FulfilmentType.riderDelivery && _activeQuote == null) {
      setState(() {
        _isProcessingStk = false;
        _stkStatusMessage = null;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _quoteError ??
                  'Live delivery quote is required before placing a delivery order. Please retry or select Counter Pickup.',
            ),
          ),
        );
      return;
    }
    final deliveryFee = _fulfilment == FulfilmentType.counterPickup
        ? 0.0
        : _activeQuote!.deliveryFee;
    final total =
        (subtotal - promoDiscount + deliveryFee).clamp(0.0, double.infinity);

    try {
      final isMpesa = _paymentMethod == PaymentMethod.mpesaStk;
      final result = await ref.read(ordersProvider.notifier).submitOrder(
            items: items,
            fulfilmentType: _fulfilment,
            paymentMethod: _paymentMethod,
            subtotal: subtotal,
            discount: promoDiscount,
            deliveryFee: deliveryFee,
            total: total,
            customerName: customerName,
            customerEmail: _emailController.text.trim().isEmpty
                ? null
                : _emailController.text.trim(),
            deliveryAddress: selectedAddress,
            deliveryQuoteToken: _fulfilment == FulfilmentType.riderDelivery
                ? _activeQuote?.deliveryQuoteToken
                : null,
            boltCategory: _fulfilment == FulfilmentType.riderDelivery
                ? (_selectedBoltCategory ?? _activeQuote?.boltCategory)
                : null,
            mpesaPhone: normalizedMpesaPhone,
            promoCode: activeVoucher?.code,
            // Do NOT add unpaid M-Pesa STK attempts to confirmed orders until Daraja confirms payment.
            addToConfirmedOrders: !isMpesa,
          );

      if (!mounted) return;

      // Live M-Pesa STK Push: wait for real Daraja payment confirmation before
      // clearing cart or going to Order Confirmed.
      if (isMpesa &&
          result.checkoutRequestId != null &&
          result.checkoutRequestId!.isNotEmpty) {
        setState(() {
          _isProcessingStk = false;
          _stkStatusMessage = null;
        });

        final outcome = await MpesaVerificationDialog.show(
          context,
          orderNumber: result.order.orderNumber,
          amount: total,
          phoneNumber: normalizedMpesaPhone ?? '',
          initialMessage: result.stkMessage ??
              'M-Pesa prompt sent to your phone. Enter your M-Pesa PIN to confirm payment.',
          checkStatus: () =>
              ref.read(ordersProvider.notifier).checkPaymentStatus(
                    orderNumber: result.order.orderNumber,
                    checkoutRequestId: result.checkoutRequestId!,
                  ),
        );

        if (!mounted) return;

        if (outcome != null && outcome.isPaid) {
          final paidOrder = result.order.copyWithPaid(
            mpesaReceiptNumber: outcome.mpesaReceiptNumber,
          );
          ref.read(ordersProvider.notifier).recordConfirmedOrder(paidOrder);
          await ref.read(incompleteOrdersProvider.notifier).clearAll();
          await LutonNotificationService.instance.showPaymentConfirmed(
            orderNumber: paidOrder.orderNumber,
            amountLabel: formatKsh(paidOrder.total),
            receipt: outcome.mpesaReceiptNumber,
          );
          if (!mounted) return;

          ref.read(cartProvider.notifier).clearCart();
          ref.read(promoVoucherProvider.notifier).clear();
          context.go('/order-confirmation/${paidOrder.orderNumber}');
          return;
        }

        // Cancelled, failed, or timed out: NEVER go to Order Confirmed and keep cart intact.
        final reason = outcome?.message ??
            'Payment cancelled on your phone. Complete payment to dispatch your order.';
        await ref.read(incompleteOrdersProvider.notifier).recordIncomplete(
              IncompleteOrder(
                orderNumber: result.order.orderNumber,
                total: total,
                itemCount: items.fold<int>(0, (sum, i) => sum + i.quantity),
                mpesaPhone: normalizedMpesaPhone ?? '',
                reason: reason,
                createdAt: DateTime.now(),
              ),
              scheduleNotification: true,
            );

        if (!mounted) return;
        if (outcome?.retryRequested == true) {
          await _refreshDeliveryQuote();
          if (mounted) {
            await _placeOrder();
          }
          return;
        }

        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                outcome?.status == MpesaOutcomeStatus.cancelled
                    ? 'Payment cancelled. Your items are saved — we\'ll remind you to complete your order.'
                    : reason,
              ),
            ),
          );
        return;
      }

      // Non-M-Pesa (Counter Settlement) or test stub without live CheckoutRequestID:
      if (isMpesa) {
        ref.read(ordersProvider.notifier).recordConfirmedOrder(result.order);
      }
      await ref.read(incompleteOrdersProvider.notifier).clearAll();
      if (!mounted) return;

      ref.read(cartProvider.notifier).clearCart();
      ref.read(promoVoucherProvider.notifier).clear();

      setState(() {
        _isProcessingStk = false;
        _stkStatusMessage = null;
      });

      context.go('/order-confirmation/${result.order.orderNumber}');
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessingStk = false;
        _stkStatusMessage = null;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(cartProvider);
    final subtotal = ref.watch(cartTotalProvider);
    final promoDiscount = ref.watch(cartPromoDiscountProvider);
    final needsRx = ref.watch(needsPrescriptionProvider);
    final addresses = ref.watch(addressesProvider);
    final defaultAddr = ref.watch(defaultAddressProvider);
    final preferredBranch = ref.watch(appBootstrapProvider).preferredBranch;
    final prescriptions = ref.watch(prescriptionsProvider);
    final usableSavedRx =
        prescriptions.where((rx) => rx.isUsableForCheckout).toList();

    final effectiveAddressId = _selectedAddressId ?? defaultAddr?.id;
    final activeQuote = _fulfilment == FulfilmentType.counterPickup
        ? OrderRepository.counterPickupQuote
        : _activeQuote;
    final deliveryFee = _fulfilment == FulfilmentType.counterPickup
        ? 0.0
        : (activeQuote?.deliveryFee ?? 0.0);
    final grandTotal =
        (subtotal - promoDiscount + deliveryFee).clamp(0.0, double.infinity);

    return Scaffold(
      backgroundColor: LutonColors.background,
      appBar: AppBar(
        backgroundColor: LutonColors.cardWhite,
        foregroundColor: LutonColors.inkPrimary,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: LutonColors.hairline),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Checkout & Payment',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkPrimary,
              ),
            ),
            Text(
              'Secure M-Pesa • PPB ${LutonBrandInfo.licenceNumber}',
              style: TextStyle(
                fontSize: 10.5,
                color: LutonColors.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
        children: [
          // Sleek Amazon-style 3-Step Checkout Progress Strip.
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: LutonColors.cardWhite,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: LutonColors.hairline),
            ),
            child: const Row(
              children: [
                Flexible(
                  flex: 3,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          size: 15,
                          color: LutonColors.primaryGreen,
                        ),
                        SizedBox(width: 4),
                        Text(
                          '1. Fulfilment',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.primaryGreenDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Divider(
                    indent: 4,
                    endIndent: 4,
                    color: LutonColors.otcBadgeBorder,
                  ),
                ),
                Flexible(
                  flex: 3,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.payments_outlined,
                          size: 15,
                          color: LutonColors.primaryGreen,
                        ),
                        SizedBox(width: 4),
                        Text(
                          '2. M-Pesa',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Divider(
                    indent: 4,
                    endIndent: 4,
                    color: LutonColors.hairline,
                  ),
                ),
                Flexible(
                  flex: 3,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified_outlined,
                          size: 15,
                          color: LutonColors.inkMuted,
                        ),
                        SizedBox(width: 4),
                        Text(
                          '3. Confirm',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: LutonColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Hard Compliance Lock Banner when Rx items lack a script.
          if (needsRx) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: LutonColors.rxBadgeBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: LutonColors.accentRed, width: 1.2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.lock_rounded,
                        color: LutonColors.accentRed,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Checkout Locked • Rx Script Required',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.accentRed,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Kenya Pharmacy & Poisons Board regulations require a valid prescription before dispensing Rx medicines.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: LutonColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () => context.push('/upload-rx'),
                        style: FilledButton.styleFrom(
                          backgroundColor: LutonColors.accentRed,
                        ),
                        icon: const Icon(
                          Icons.document_scanner_rounded,
                          size: 16,
                        ),
                        label: const Text('Upload Rx Now'),
                      ),
                      if (usableSavedRx.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () {
                            ref
                                .read(cartProvider.notifier)
                                .attachPrescriptionToPendingRx(
                                  usableSavedRx.first.filePath,
                                );
                          },
                          icon: const Icon(Icons.link_rounded, size: 16),
                          label: Text('Attach ${usableSavedRx.first.id}'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // 0. Customer Details (matching pharmacy.lutonhospital.co.ke/checkout).
          const _SectionTitle('Your Details'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Column(
                children: [
                  TextField(
                    controller: _nameController,
                    enabled: !_isProcessingStk,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Full Name *',
                      hintText: 'Enter your full name',
                      prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _emailController,
                    enabled: !_isProcessingStk,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email Address (Optional)',
                      hintText: 'name@example.com',
                      prefixIcon: Icon(Icons.email_outlined, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 1. Fulfilment Toggle (Pickup vs Bolt Send Delivery).
          const _SectionTitle('1. Delivery or Pickup'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _FulfilmentOptionCard(
                  selected: _fulfilment == FulfilmentType.counterPickup,
                  icon: Icons.storefront_rounded,
                  title: 'Pickup',
                  subtitle: 'Luton Pharmacy • FREE',
                  onTap: () {
                    setState(
                      () => _fulfilment = FulfilmentType.counterPickup,
                    );
                    _refreshDeliveryQuote();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _FulfilmentOptionCard(
                  selected: _fulfilment == FulfilmentType.riderDelivery,
                  icon: Icons.two_wheeler_rounded,
                  title: 'Bolt Send Delivery',
                  subtitle: _isLoadingQuote &&
                          _fulfilment == FulfilmentType.riderDelivery
                      ? 'Fetching Bolt quote...'
                      : (_fulfilment == FulfilmentType.riderDelivery &&
                              _quoteError != null
                          ? 'Choose on map'
                          : (activeQuote != null &&
                                  _fulfilment == FulfilmentType.riderDelivery
                              ? '${activeQuote.boltCategoryLabel ?? 'Bolt Send'} • ${CurrencyFormatter.kes(activeQuote.deliveryFee)}'
                              : 'Live Bolt Send pricing')),
                  onTap: () {
                    setState(
                      () => _fulfilment = FulfilmentType.riderDelivery,
                    );
                    final hasSavedCoords = ref
                        .read(addressesProvider)
                        .any((a) => a.hasCoordinates);
                    if (!hasSavedCoords) {
                      _useCurrentGpsLocation();
                    } else {
                      _refreshDeliveryQuote();
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (_fulfilment == FulfilmentType.counterPickup)
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.local_hospital_rounded,
                  color: LutonColors.primaryGreen,
                ),
                title: Text(
                  'Luton Pharmacy ($preferredBranch)',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: const Text(
                  'China Centre, Ngong Road • Free collection after verification',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Delivery Location',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: _isDetectingGps
                                ? null
                                : _useCurrentGpsLocation,
                            icon: _isDetectingGps
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.my_location_rounded, size: 16),
                            label: Text(
                              _isDetectingGps
                                  ? 'Locating...'
                                  : 'Use My Location',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: LutonColors.primaryGreenTint,
                              foregroundColor: LutonColors.primaryGreenDark,
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _pickLocationFromMap(),
                            icon: const Icon(Icons.search_rounded, size: 16),
                            label: const Text(
                              'Search / Map',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: LutonColors.inkPrimary,
                              side: const BorderSide(color: LutonColors.hairline),
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (addresses.isEmpty) ...[
                      const SizedBox(height: 10),
                      InkWell(
                        onTap: () => _pickLocationFromMap(),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: LutonColors.hairline,
                            ),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.add_location_alt_outlined,
                                color: LutonColors.inkPrimary,
                                size: 26,
                              ),
                              SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Search Apartment, Business or Use GPS',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: LutonColors.inkPrimary,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Tap "Use My Location" for live GPS or search your apartment, office, mall, or road for live Bolt Send fares.',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: LutonColors.inkSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: LutonColors.inkMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else ...[
                      ...addresses.map((address) {
                        final isSelected = address.id == effectiveAddressId;
                        return Container(
                          margin: const EdgeInsets.only(top: 8),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? LutonColors.primarySoftGreen
                                : LutonColors.background,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected
                                  ? LutonColors.primaryGreen
                                  : LutonColors.border,
                            ),
                          ),
                          child: ListTile(
                            dense: true,
                            onTap: () {
                              setState(() => _selectedAddressId = address.id);
                              _refreshDeliveryQuote();
                            },
                            leading: Icon(
                              isSelected
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              color: isSelected
                                  ? LutonColors.primaryGreen
                                  : LutonColors.textMuted,
                              size: 20,
                            ),
                            title: Text(
                              address.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            subtitle: Text(
                              [
                                address.formattedLine,
                                if (address.hasCoordinates)
                                  'GPS: ${address.coordinatesLabel}',
                                if (address.phone.isNotEmpty)
                                  '${address.recipientName} • ${address.phone}',
                              ].join('\n'),
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.edit_location_alt_outlined,
                                  size: 19),
                              tooltip: 'Edit or re-pin',
                              onPressed: () =>
                                  _openAddEditAddressSheet(existing: address),
                            ),
                          ),
                        );
                      }),
                    ],
                    if (activeQuote != null &&
                        activeQuote.boltOptions.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Select Bolt Send Option',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: LutonColors.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ...activeQuote.boltOptions.map((opt) {
                        final selected =
                            opt.key ==
                                (_selectedBoltCategory ??
                                    activeQuote.boltCategory);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            color: selected
                                ? LutonColors.primaryGreenTint
                                : LutonColors.cardWhite,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selected
                                  ? LutonColors.primaryGreen
                                  : LutonColors.hairline,
                              width: selected ? 1.4 : 1,
                            ),
                          ),
                          child: ListTile(
                            dense: true,
                            onTap: () =>
                                _refreshDeliveryQuote(boltCategory: opt.key),
                            leading: Icon(
                              selected
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              size: 19,
                              color: selected
                                  ? LutonColors.primaryGreen
                                  : LutonColors.inkMuted,
                            ),
                            title: Text(
                              opt.label,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            subtitle: Text(
                              opt.etaMinutes > 0
                                  ? 'Live Bolt Send • ~${opt.etaMinutes} mins dispatch'
                                  : 'Live Bolt Send • Includes all charges',
                              style: const TextStyle(fontSize: 11),
                            ),
                            trailing: Text(
                              CurrencyFormatter.kes(opt.deliveryFee),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: LutonColors.accentRed,
                              ),
                            ),
                          ),
                        );
                      }),
                      const Text(
                        'Delivery estimate includes all charges. Dispatched after pharmacy checks.',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: LutonColors.inkMuted,
                        ),
                      ),
                    ],
                    if (_quoteError != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: LutonColors.rxBadgeBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: LutonColors.rxBadgeBorder),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: LutonColors.accentRed,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _quoteError!,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: LutonColors.accentRed,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _refreshDeliveryQuote,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

          // 2. Payment Method Selector (Defaults to M-Pesa STK Push).
          const SizedBox(height: 16),
          const _SectionTitle('2. Payment Method'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PaymentOptionTile(
                    selected: _paymentMethod == PaymentMethod.mpesaStk,
                    icon: Icons.phone_android_rounded,
                    title: 'M-Pesa STK Push (Recommended)',
                    subtitle: 'Instant Safaricom mobile prompt to your phone',
                    badge: 'INSTANT',
                    onTap: () =>
                        setState(() => _paymentMethod = PaymentMethod.mpesaStk),
                  ),
                  if (_paymentMethod == PaymentMethod.mpesaStk) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _mpesaPhoneController,
                      enabled: !_isProcessingStk,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d\s+]')),
                      ],
                      decoration: InputDecoration(
                        labelText: 'M-Pesa Phone Number',
                        hintText: '7XX XXX XXX',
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
                            color: LutonColors.primarySoftGreen,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            '+254',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              color: LutonColors.primaryDarkGreen,
                            ),
                          ),
                        ),
                        prefixIconConstraints: const BoxConstraints(
                          minWidth: 0,
                          minHeight: 0,
                        ),
                      ),
                    ),
                    if (_stkStatusMessage != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: LutonColors.primarySoftGreen,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: LutonColors.primaryGreen,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _stkStatusMessage!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: LutonColors.primaryDarkGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                  const Divider(height: 18),
                  _PaymentOptionTile(
                    selected: _paymentMethod == PaymentMethod.payOnPickup,
                    icon: Icons.payments_outlined,
                    title: 'Pay at Counter / Delivery',
                    subtitle: 'Cash, Card, or M-Pesa Till on handover',
                    onTap: () => setState(
                      () => _paymentMethod = PaymentMethod.payOnPickup,
                    ),
                  ),
                  const Divider(height: 18),
                  _PaymentOptionTile(
                    selected: _paymentMethod == PaymentMethod.insuranceSha,
                    icon: Icons.health_and_safety_outlined,
                    title: 'Hospital Insurance / SHA Pre-Auth',
                    subtitle: 'Verified at Luton Hospital billing desk',
                    onTap: () => setState(
                      () => _paymentMethod = PaymentMethod.insuranceSha,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3. Order Summary.
          const SizedBox(height: 16),
          const _SectionTitle('3. Order Summary'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  ...items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${item.quantity}x ${item.product.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            CurrencyFormatter.kes(item.lineTotal),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 18),
                  _CheckoutAmountRow('Subtotal', CurrencyFormatter.kes(subtotal)),
                  if (promoDiscount > 0) ...[
                    const SizedBox(height: 5),
                    _CheckoutAmountRow(
                      'Voucher Discount',
                      '-${CurrencyFormatter.kes(promoDiscount)}',
                      valueColor: LutonColors.primaryGreen,
                    ),
                  ],
                  const SizedBox(height: 5),
                  _CheckoutAmountRow(
                    _fulfilment == FulfilmentType.counterPickup
                        ? 'Luton Counter Pickup'
                        : 'Nairobi Rider Delivery',
                    deliveryFee == 0
                        ? 'FREE'
                        : CurrencyFormatter.kes(deliveryFee),
                    valueColor: deliveryFee == 0
                        ? LutonColors.primaryGreen
                        : LutonColors.textPrimary,
                  ),
                  const Divider(height: 18),
                  Row(
                    children: [
                      const Text(
                        'Total Payable',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        CurrencyFormatter.kes(grandTotal),
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: LutonColors.accentRed,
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
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        decoration: const BoxDecoration(
          color: LutonColors.surface,
          border: Border(top: BorderSide(color: LutonColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: (needsRx || _isProcessingStk || items.isEmpty)
                  ? null
                  : _placeOrder,
              icon: _isProcessingStk
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      needsRx
                          ? Icons.lock_rounded
                          : Icons.check_circle_outline_rounded,
                      size: 18,
                    ),
              label: Text(
                needsRx
                    ? 'Attach Rx Script to Unlock'
                    : _isProcessingStk
                        ? 'Confirming M-Pesa Payment...'
                        : 'Place Order • ${CurrencyFormatter.kes(grandTotal)}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w800,
        color: LutonColors.textPrimary,
      ),
    );
  }
}

class _FulfilmentOptionCard extends StatelessWidget {
  const _FulfilmentOptionCard({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? LutonColors.primarySoftGreen : LutonColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? LutonColors.primaryGreen : LutonColors.border,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                color: selected
                    ? LutonColors.primaryGreen
                    : LutonColors.textSecondary,
                size: 22,
              ),
              const SizedBox(height: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: selected
                      ? LutonColors.primaryDarkGreen
                      : LutonColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: LutonColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentOptionTile extends StatelessWidget {
  const _PaymentOptionTile({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
  });

  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        children: [
          Icon(
            selected
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_off_rounded,
            color: selected ? LutonColors.primaryGreen : LutonColors.textMuted,
            size: 20,
          ),
          const SizedBox(width: 10),
          Icon(icon, color: LutonColors.primaryDarkGreen, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: LutonColors.textPrimary,
                        ),
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: LutonColors.primarySoftGreen,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          badge!,
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.primaryDarkGreen,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: LutonColors.textMuted,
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

class _CheckoutAmountRow extends StatelessWidget {
  const _CheckoutAmountRow(
    this.label,
    this.value, {
    this.valueColor = LutonColors.textPrimary,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              color: LutonColors.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
