import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apps/core/api_config.dart';
import 'package:apps/core/formatters.dart';
import 'package:apps/core/media_url.dart';
import 'package:apps/main.dart';
import 'package:apps/models/brand.dart';
import 'package:apps/models/cart_item.dart';
import 'package:apps/models/category.dart';
import 'package:apps/models/delivery_address.dart';
import 'package:apps/models/delivery_quote.dart';
import 'package:apps/models/pharmacy_order.dart';
import 'package:apps/models/prescription_record.dart';
import 'package:apps/models/product.dart';
import 'package:apps/providers/auth_provider.dart';
import 'package:apps/providers/cart_provider.dart';
import 'package:apps/providers/catalog_provider.dart';
import 'package:apps/providers/orders_provider.dart';
import 'package:apps/repositories/catalog_repository.dart';
import 'package:apps/repositories/order_repository.dart';
import 'package:apps/services/api_client.dart';
import 'package:apps/services/auth_service.dart';
import 'package:apps/services/mock_catalog_service.dart';
import 'package:apps/services/secure_storage_service.dart';

/// Test-only repository stub so UI tests exercise Checkout -> Confirmation
/// without shipping any mock payment/order fallbacks in production `lib/`.
class _TestOrderRepository extends OrderRepository {
  _TestOrderRepository()
      : super(apiClient: ApiClient(storage: SecureStorageService()));

  @override
  Future<DeliveryQuote> fetchDeliveryQuote({
    required FulfilmentType fulfilmentType,
    required double subtotal,
    DeliveryAddress? address,
    String? boltCategory,
  }) async {
    if (fulfilmentType == FulfilmentType.counterPickup) {
      return OrderRepository.counterPickupQuote;
    }
    return const DeliveryQuote(
      fulfilmentType: FulfilmentType.riderDelivery,
      deliveryFee: 779,
      freeDeliveryThreshold: 0,
      etaText: 'Bolt Send • ~15 mins dispatch',
      zoneLabel: 'Bolt Send Motorbike',
      pricingMode: 'bolt',
      deliveryQuoteToken: 'test-bolt-token',
      boltCategory: 'bolt-motorbike',
      boltCategoryLabel: 'Bolt Send Motorbike',
      boltOptions: [
        BoltDeliveryOption(
          key: 'bolt-motorbike',
          label: 'Bolt Send Motorbike',
          deliveryFee: 779,
          etaSeconds: 900,
        ),
      ],
      isFromApi: true,
    );
  }

  @override
  Future<List<PharmacyOrder>?> fetchOrders() async => const [];

  @override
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
    final order = PharmacyOrder(
      id: 'LHP-TEST-0001',
      orderNumber: 'LHP-TEST-0001',
      createdAt: DateTime.now(),
      items: List<CartItem>.unmodifiable(items),
      fulfilmentType: fulfilmentType,
      paymentMethod: paymentMethod,
      status: OrderStatus.confirmed,
      paymentStatus: 'pending',
      subtotal: subtotal,
      discount: discount,
      deliveryFee: deliveryFee,
      total: total,
      deliveryAddress: deliveryAddress,
      mpesaPhone: mpesaPhone,
      hasPrescriptionItems:
          items.any((item) => item.product.requiresPrescription),
    );
    return OrderCreateResult(
      order: order,
      isFromApi: true,
      stkMessage: 'M-Pesa STK Push sent. Enter your PIN to confirm.',
    );
  }
}

class _TestCatalogNotifier extends CatalogNotifier {
  @override
  CatalogState build() {
    return CatalogState(
      categories: CatalogRepository.fallbackCategories(),
      brands: CatalogRepository.fallbackBrands(),
      products:
          MockCatalogService.products.where((p) => p.stockQty > 0).toList(),
      isLoading: false,
      isFromApi: true,
      lastSyncedAt: DateTime.now(),
    );
  }
}

void main() {
  testWidgets(
      'End-to-end Luton Hospital Pharmacy commerce flow across all core screens',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          catalogProvider.overrideWith(_TestCatalogNotifier.new),
          orderRepositoryProvider.overrideWithValue(_TestOrderRepository()),
        ],
        child: const LutonPharmacyApp(),
      ),
    );

    // 1. Splash Screen
    expect(find.text('Luton Hospital Pharmacy'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();

    // 2. Onboarding (3 slides) -> AuthScreen
    expect(find.text('Verified Hospital\nPharmacy'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    // 3. AuthScreen -> Phone OTP / Email / Google / Guest
    expect(find.text('Phone OTP'), findsOneWidget);
    expect(find.text('Email & Password'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    await tester.tap(find.text('Continue as Guest'));
    await tester.pumpAndSettle();

    // 4. HomeScreen & 5-Tab Navigation Shell (Home, Categories, Inbox, Cart, Account)
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();
    if (find.text('Later').evaluate().isNotEmpty) {
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Luton Hospital'), findsOneWidget);
    expect(find.byTooltip('Notification Centre'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Categories'), findsOneWidget);
    expect(find.text('Inbox'), findsOneWidget);
    expect(find.text('Cart'), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);
    expect(find.text('Flash Sales'), findsOneWidget);

    // 5. Open Flash Sales screen
    await tester.tap(find.text('Flash Sales'));
    await tester.pumpAndSettle();
    expect(find.text('Luton Flash Sales'), findsOneWidget);
    expect(find.text('DAILY HEALTH DEALS'), findsOneWidget);

    // Navigate back to Home
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // 6. Open ShopScreen via Offers quick menu
    await tester.tap(find.text('Offers'));
    await tester.pumpAndSettle();
    expect(find.text('Shop All'), findsOneWidget);

    // 7. Open Product Detail Page via explicit "View" button
    final firstViewBtn = find.text('View').first;
    await tester.ensureVisible(firstViewBtn);
    await tester.pumpAndSettle();
    await tester.tap(firstViewBtn);
    await tester.pumpAndSettle();

    expect(find.text('Delivery & Pickup Location'), findsOneWidget);
    expect(find.text('Add To Cart'), findsOneWidget);
    expect(find.text('Order Now'), findsOneWidget);

    // 8. Add To Cart from PDP -> Open Cart -> Checkout -> Order Confirmed
    await tester.tap(find.text('Add To Cart'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Open Cart'));
    await tester.pumpAndSettle();
    expect(find.text('CART SUMMARY'), findsOneWidget);
    expect(find.text('OTC Medicines & Wellness'), findsOneWidget);

    await tester.tap(find.textContaining('Checkout ('));
    await tester.pumpAndSettle();
    expect(find.text('Checkout & Payment'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Full Name *'),
      'Kevin Kiprop',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'M-Pesa Phone Number'),
      '712345678',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Place Order'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('Order Confirmed'), findsOneWidget);
    expect(find.text('Thank You! Order Received'), findsOneWidget);
  });

  test(
      'Production hardening: ApiClient & OrderRepository never silently fall back to dummy data',
      () async {
    expect(ApiClient.allowOfflineFallbacks, isFalse);

    final dioError = DioException(
      requestOptions: RequestOptions(path: '/orders'),
      type: DioExceptionType.connectionError,
    );
    expect(ApiClient.isReachabilityError(dioError), isFalse);
    expect(
      ApiClient.formatNetworkError(dioError),
      contains('internet connection'),
    );

    final failingDio = Dio(
      BaseOptions(baseUrl: 'https://invalid.local/api/v1'),
    )..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
            ),
          ),
        ),
      );
    final repo = OrderRepository(
      apiClient: ApiClient(
        storage: SecureStorageService(),
        dio: failingDio,
      ),
    );

    await expectLater(
      repo.fetchDeliveryQuote(
        fulfilmentType: FulfilmentType.riderDelivery,
        subtotal: 1200,
      ),
      throwsA(isA<FormatException>()),
    );

    final sampleProduct = MockCatalogService.products.first;
    await expectLater(
      repo.createOrder(
        items: [CartItem(product: sampleProduct, quantity: 1)],
        fulfilmentType: FulfilmentType.counterPickup,
        paymentMethod: PaymentMethod.mpesaStk,
        subtotal: sampleProduct.effectivePrice,
        discount: 0,
        deliveryFee: 0,
        total: sampleProduct.effectivePrice,
        mpesaPhone: '+254712345678',
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test(
      'KES formatters, MediaUrlResolver, strict Rx parsing, brand leak prevention & stock-only filtering',
      () {
    expect(ApiConfig.baseUrl, 'https://pharmacy.lutonhospital.co.ke/api/v1');
    expect(formatKsh(1580), 'KES 1,580');
    expect(formatKsh(295.0), 'KES 295');
    expect(discountPercent(1000, 750), 25);
    expect(discountPercent(1000, 1000), isNull);

    expect(
      MediaUrlResolver.resolve('/public/storage/products/panadol.jpg'),
      'https://pharmacy.lutonhospital.co.ke/public/storage/products/panadol.jpg',
    );
    expect(
      MediaUrlResolver.resolve('products/panadol.jpg'),
      'https://pharmacy.lutonhospital.co.ke/storage/products/panadol.jpg',
    );

    final numericLeakProduct = ProductDto.fromJson({
      'id': 99,
      'brand': 1,
      'brand_id': 1,
      'pack_size': '1',
      'thumbnail': '/storage/products/test.jpg',
      'name': 'Test Antibiotic',
      'price': 500,
      'sale_price': 400,
      'stock_quantity': 10,
      'requires_prescription': 0,
    });
    expect(numericLeakProduct.displayBrand, 'Luton Hospital Pharmacy');
    expect(numericLeakProduct.displayPackSize, isEmpty);
    expect(numericLeakProduct.hasDiscount, isTrue);
    expect(numericLeakProduct.discountPercent, 20);

    for (final truthy in [true, 1, '1', 'true', 'TRUE']) {
      final p = ProductDto.fromJson({
        'id': 'rx-$truthy',
        'name': 'Rx Med',
        'price': 500,
        'requires_prescription': truthy,
        'stock_quantity': 10,
      });
      expect(p.requiresPrescription, isTrue);
    }

    for (final falsy in [false, 0, '0', 'false', null, 'yes', 2, '']) {
      final p = ProductDto.fromJson({
        'id': 'otc-$falsy',
        'name': 'OTC Med',
        'price': 500,
        'requires_prescription': falsy,
        'stock_quantity': 10,
      });
      expect(p.requiresPrescription, isFalse);
    }

    final inStock = numericLeakProduct.copyWith(id: '1', stockQty: 12);
    final lowStock = numericLeakProduct.copyWith(id: '2', stockQty: 3);
    final outOfStock = numericLeakProduct.copyWith(id: '3', stockQty: 0);

    expect(inStock.stockStatus, StockStatus.inStock);
    expect(lowStock.stockStatus, StockStatus.lowStock);
    expect(outOfStock.stockStatus, StockStatus.outOfStock);

    final state = CatalogState(
      categories: const [Category(id: '7', name: 'Pain Relief', slug: 'pain-relief')],
      brands: const [Brand(id: '3', name: 'GSK', slug: 'gsk', productCount: 2)],
      products: [inStock, lowStock, outOfStock],
    );
    expect(state.inStockProducts.length, 2);

    final rx = PrescriptionDto.fromJson({
      'id': 91,
      'prescription_number': 'RX-LUT-0091',
      'status': 'needs_clarification',
      'pharmacist_note': 'Clearer photo needed',
      'file_url': 'https://pharmacy.lutonhospital.co.ke/storage/rx/91.jpg',
      'created_at': '2026-12-20T10:15:00Z',
    });
    expect(rx.status, PrescriptionStatus.needsClarification);

    final order = OrderDto.fromJson({
      'id': 501,
      'order_number': 'LTN-2026-0501',
      'order_status': 'out_for_delivery',
      'payment_status': 'paid',
      'subtotal': 1850,
      'delivery_fee': 150,
      'total_amount': 2000,
      'requires_prescription': true,
      'mpesa_receipt_number': 'UDM9X11ABC',
      'delivery': {
        'status': 'in_transit',
        'rider_name': 'David Otieno',
        'tracking_number': 'TRK-501',
      },
    });
    expect(order.delivery?.riderName, 'David Otieno');

    final quote = DeliveryQuote.fromJson(
      {'delivery_fee': 150, 'free_delivery_threshold': 2500},
      fulfilmentType: FulfilmentType.riderDelivery,
      fallbackThreshold: 2500,
    );
    expect(quote.fee, 150);
  });

  test('AuthService (OTP + Email + Google) & CartNotifier Rx gating', () async {
    expect(MockLutonAuthService.normalizeKenyaPhone('0712345678'), '+254712345678');

    final container = ProviderContainer(
      overrides: [
        authServiceProvider.overrideWithValue(MockLutonAuthService()),
      ],
    );
    addTearDown(container.dispose);

    final authNotifier = container.read(authProvider.notifier);
    await authNotifier.sendOtp('+254712345678');
    expect(
      await authNotifier.verifyOtp(
        normalizedPhone: '+254712345678',
        otpCode: '123456',
      ),
      isTrue,
    );
    await authNotifier.signOut();
    expect(
      await authNotifier.signInWithEmail(
        email: 'patient@lutonhospital.co.ke',
        password: 'password123',
      ),
      isTrue,
    );

    final otcProduct = MockCatalogService.products
        .firstWhere((p) => !p.requiresPrescription);
    final rxProduct = MockCatalogService.products
        .firstWhere((p) => p.requiresPrescription);

    final cartNotifier = container.read(cartProvider.notifier);
    cartNotifier.addItem(otcProduct);
    cartNotifier.addItem(rxProduct);
    expect(container.read(needsPrescriptionProvider), isTrue);

    cartNotifier.attachPrescription(rxProduct.id, '/tmp/rx_sample.jpg');
    expect(container.read(needsPrescriptionProvider), isFalse);
  });
}
