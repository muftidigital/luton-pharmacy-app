import 'package:dio/dio.dart';

import '../core/api_config.dart';
import '../models/cart_item.dart';
import '../models/delivery_address.dart';
import '../models/delivery_quote.dart';
import '../models/pharmacy_order.dart';
import '../providers/cart_provider.dart';
import '../services/api_client.dart';

class OrderCreateResult {
  const OrderCreateResult({
    required this.order,
    required this.isFromApi,
    this.stkMessage,
    this.checkoutRequestId,
  });

  final PharmacyOrder order;
  final bool isFromApi;
  final String? stkMessage;
  final String? checkoutRequestId;
}

class PaymentPollResult {
  const PaymentPollResult({
    required this.paid,
    required this.cancelled,
    required this.failed,
    required this.pending,
    required this.message,
    this.mpesaReceiptNumber,
  });

  final bool paid;
  final bool cancelled;
  final bool failed;
  final bool pending;
  final String message;
  final String? mpesaReceiptNumber;
}

class OrderRepository {
  OrderRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  /// Official zero-fee counter collection quote (Luton Hospital Pharmacy, China Centre, Ngong Road).
  static const DeliveryQuote counterPickupQuote = DeliveryQuote(
    fulfilmentType: FulfilmentType.counterPickup,
    deliveryFee: 0,
    freeDeliveryThreshold: kFreeDeliveryThresholdKes,
    etaText: 'Collect after pharmacist verification',
    zoneLabel: 'Luton Hospital Pharmacy, China Centre, Ngong Road',
    pricingMode: 'pickup',
    isFromApi: true,
  );

  /// Fetches a live Bolt Send delivery quote from `GET /api/v1/delivery/quote`.
  /// Never fabricates dummy rider fares when the backend is unreachable.
  Future<DeliveryQuote> fetchDeliveryQuote({
    required FulfilmentType fulfilmentType,
    required double subtotal,
    DeliveryAddress? address,
    String? boltCategory,
  }) async {
    if (fulfilmentType == FulfilmentType.counterPickup) {
      return counterPickupQuote;
    }

    final params = <String, dynamic>{
      'fulfilment_type': 'delivery',
      'delivery_method': 'delivery',
      'delivery_type': 'delivery',
      'subtotal': subtotal,
      if (boltCategory != null && boltCategory.trim().isNotEmpty)
        'bolt_category': boltCategory.trim(),
      if (address != null) ...{
        'estate': address.estate,
        'delivery_area': address.area.isNotEmpty ? address.area : address.estate,
        'landmark': address.landmark,
        'city': address.city,
        if (address.hasCoordinates) ...{
          'delivery_latitude': address.latitude,
          'delivery_longitude': address.longitude,
          'latitude': address.latitude,
          'longitude': address.longitude,
        },
      },
    };

    try {
      final response = await _api.get(
        ApiConfig.deliveryQuote,
        queryParameters: params,
      );
      final unwrapped = ApiClient.unwrapData(response.data);
      if (unwrapped is Map<String, dynamic>) {
        return DeliveryQuote.fromJson(
          unwrapped,
          fulfilmentType: fulfilmentType,
          fallbackThreshold: kFreeDeliveryThresholdKes,
        );
      }
      throw const FormatException(
        'Live Bolt Send quote response was invalid. Please retry or select pharmacy pickup.',
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 405) {
        try {
          final postResp = await _api.post(
            ApiConfig.deliveryQuote,
            data: params,
          );
          final unwrapped = ApiClient.unwrapData(postResp.data);
          if (unwrapped is Map<String, dynamic>) {
            return DeliveryQuote.fromJson(
              unwrapped,
              fulfilmentType: fulfilmentType,
              fallbackThreshold: kFreeDeliveryThresholdKes,
            );
          }
        } on DioException catch (postErr) {
          throw FormatException(
            ApiClient.formatNetworkError(
              postErr,
              fallback:
                  'Live Bolt Send quote unavailable. Please retry or select pharmacy pickup.',
            ),
          );
        }
      }
      throw FormatException(
        ApiClient.formatNetworkError(
          e,
          fallback:
              'Live Bolt Send quote unavailable. Please retry or select pharmacy pickup.',
        ),
      );
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException(
        'Live Bolt Send quote unavailable. Please retry or select pharmacy pickup.',
      );
    }
  }

  /// Fetches live authenticated orders from `GET /orders`.
  Future<List<PharmacyOrder>?> fetchOrders() async {
    final token = await _api.readToken();
    if (token == null || token.isEmpty) return null;

    try {
      final response = await _api.get(ApiConfig.orders);
      final unwrapped = ApiClient.unwrapData(response.data);
      final rawList = unwrapped is List
          ? unwrapped
          : (unwrapped is Map<String, dynamic> && unwrapped['data'] is List
              ? unwrapped['data'] as List
              : (unwrapped is Map<String, dynamic> &&
                      unwrapped['orders'] is List
                  ? unwrapped['orders'] as List
                  : null));
      if (rawList != null) {
        return rawList
            .whereType<Map<String, dynamic>>()
            .map(PharmacyOrder.fromJson)
            .toList();
      }
      throw const FormatException('Unable to parse orders from server.');
    } on DioException catch (e) {
      throw FormatException(
        ApiClient.formatNetworkError(
          e,
          fallback: 'Unable to load your orders. Check your connection and retry.',
        ),
      );
    }
  }

  /// Submits a live order (guest or authenticated) to `POST /api/v1/orders`
  /// with Bolt Send quote token and live production M-Pesa STK Push.
  Future<OrderCreateResult> createOrder({
    required List<CartItem> items,
    required FulfilmentType fulfilmentType,
    required PaymentMethod paymentMethod,
    required double subtotal,
    required double discount,
    required double deliveryFee,
    required double total,
    String? customerName,
    String? customerEmail,
    DeliveryAddress? deliveryAddress,
    String? deliveryQuoteToken,
    String? boltCategory,
    String? mpesaPhone,
    String? promoCode,
  }) async {
    final hasRx = items.any((item) => item.product.requiresPrescription);
    final isPickup = fulfilmentType == FulfilmentType.counterPickup;

    try {
      final response = await _api.post(
        ApiConfig.orders,
        data: <String, dynamic>{
          if (customerName != null && customerName.trim().isNotEmpty)
            'customer_name': customerName.trim(),
          if (customerEmail != null && customerEmail.trim().isNotEmpty)
            'customer_email': customerEmail.trim(),
          'fulfilment_type': isPickup ? 'counter_pickup' : 'delivery',
          'delivery_method': isPickup ? 'pickup' : 'delivery',
          'payment_method': switch (paymentMethod) {
            PaymentMethod.mpesaStk => 'mpesa_stk',
            PaymentMethod.payOnPickup => 'cash_on_delivery',
            PaymentMethod.insuranceSha => 'insurance_sha',
          },
          'requires_prescription': hasRx,
          if (mpesaPhone != null && mpesaPhone.trim().isNotEmpty)
            'mpesa_phone': mpesaPhone.trim(),
          if (promoCode != null && promoCode.isNotEmpty)
            'promo_code': promoCode,
          if (!isPickup &&
              deliveryQuoteToken != null &&
              deliveryQuoteToken.trim().isNotEmpty)
            'delivery_quote_token': deliveryQuoteToken.trim(),
          if (!isPickup &&
              boltCategory != null &&
              boltCategory.trim().isNotEmpty)
            'bolt_category': boltCategory.trim(),
          if (deliveryAddress != null && !isPickup) ...{
            'delivery_area': deliveryAddress.area.isNotEmpty
                ? deliveryAddress.area
                : deliveryAddress.estate,
            if (deliveryAddress.hasCoordinates) ...{
              'delivery_latitude': deliveryAddress.latitude,
              'delivery_longitude': deliveryAddress.longitude,
            },
            'delivery_address': deliveryAddress.formattedLine,
          },
          'items': items
              .map(
                (item) => {
                  'product_id': int.tryParse(item.product.id) ?? item.product.id,
                  'quantity': item.quantity,
                  'unit_price': item.product.effectivePrice,
                  if (item.prescriptionFilePath != null)
                    'prescription_file_url': item.prescriptionFilePath,
                },
              )
              .toList(),
        },
      );

      final unwrapped = ApiClient.unwrapData(response.data);
      if (unwrapped is Map<String, dynamic>) {
        final orderMap = unwrapped['order'] is Map<String, dynamic>
            ? unwrapped['order'] as Map<String, dynamic>
            : unwrapped;
        final order = PharmacyOrder.fromJson(orderMap);
        final stkMsg = (unwrapped['stk_message'] ??
                unwrapped['customer_message'] ??
                (response.data is Map ? response.data['message'] : null))
            ?.toString();
        final checkoutReqId = unwrapped['checkout_request_id']?.toString();
        return OrderCreateResult(
          order: order,
          isFromApi: true,
          stkMessage: stkMsg,
          checkoutRequestId: checkoutReqId,
        );
      }

      throw const FormatException(
        'Unexpected server response while creating your order. Please check Orders before retrying.',
      );
    } on DioException catch (e) {
      throw FormatException(
        ApiClient.formatNetworkError(
          e,
          fallback:
              'Unable to submit your order right now. Check your internet connection and try again.',
        ),
      );
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException(
        'Unable to submit your order right now. Please try again.',
      );
    }
  }

  /// Polls `GET /api/v1/orders/{orderNumber}/payment-status?checkout_request_id=...`
  /// to verify whether Safaricom M-Pesa confirmed, cancelled, or is still waiting.
  Future<PaymentPollResult> checkPaymentStatus({
    required String orderNumber,
    required String checkoutRequestId,
  }) async {
    try {
      final response = await _api.get(
        '${ApiConfig.orders}/$orderNumber/payment-status',
        queryParameters: {'checkout_request_id': checkoutRequestId},
      );
      final raw = response.data;
      final map = raw is Map<String, dynamic>
          ? (raw['data'] is Map<String, dynamic>
              ? raw['data'] as Map<String, dynamic>
              : raw)
          : const <String, dynamic>{};

      final paid = map['paid'] == true ||
          map['payment_status']?.toString().toLowerCase() == 'paid' ||
          map['payment_status']?.toString().toLowerCase() ==
              'confirmed_awaiting_receipt';
      final msg = (map['message'] ?? '').toString().trim();
      final lowerMsg = msg.toLowerCase();
      final statusStr = (map['status'] ?? map['payment_status'] ?? '')
          .toString()
          .toLowerCase();

      final cancelled = !paid &&
          (map['cancelled'] == true ||
              statusStr == 'cancelled' ||
              lowerMsg.contains('cancel'));
      final failed = !paid &&
          !cancelled &&
          (map['failed'] == true ||
              statusStr == 'failed' ||
              lowerMsg.contains('insufficient') ||
              lowerMsg.contains('wrong pin') ||
              lowerMsg.contains('invalid pin') ||
              lowerMsg.contains('ds timeout') ||
              lowerMsg.contains('timeout') ||
              lowerMsg.contains('expired') ||
              lowerMsg.contains('unable to lock'));
      final pending = !paid && !cancelled && !failed;

      return PaymentPollResult(
        paid: paid,
        cancelled: cancelled,
        failed: failed,
        pending: pending,
        message: msg.isNotEmpty
            ? msg
            : (paid
                ? 'M-Pesa payment confirmed!'
                : (cancelled
                    ? 'M-Pesa payment was cancelled on your phone.'
                    : 'Waiting for M-Pesa PIN confirmation...')),
        mpesaReceiptNumber: map['mpesa_receipt_number']?.toString(),
      );
    } on DioException catch (e) {
      return PaymentPollResult(
        paid: false,
        cancelled: false,
        failed: false,
        pending: true,
        message: ApiClient.extractErrorMessage(e) ??
            'Checking M-Pesa status...',
      );
    } catch (_) {
      return const PaymentPollResult(
        paid: false,
        cancelled: false,
        failed: false,
        pending: true,
        message: 'Checking M-Pesa status...',
      );
    }
  }
}
