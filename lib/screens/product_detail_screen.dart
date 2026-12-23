import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/delivery_address.dart';
import '../models/delivery_quote.dart';
import '../models/pharmacy_order.dart';
import '../models/product.dart';
import '../providers/addresses_provider.dart';
import '../providers/app_bootstrap_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/orders_provider.dart';
import '../providers/prescriptions_provider.dart';
import '../widgets/map_location_picker_sheet.dart';
import '../widgets/product_card.dart';
import '../widgets/product_image_box.dart';
import '../widgets/variant_picker_sheet.dart';

class ProductDetailScreen extends ConsumerStatefulWidget {
  const ProductDetailScreen({
    super.key,
    required this.productId,
  });

  final String productId;

  @override
  ConsumerState<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  final PageController _galleryController = PageController();
  int _galleryIndex = 0;
  int _quantity = 1;
  String? _selectedVariation;
  DeliveryQuote? _doorDeliveryQuote;
  bool _isLoadingQuote = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadLocationQuote();
    });
  }

  @override
  void dispose() {
    _galleryController.dispose();
    super.dispose();
  }

  Future<void> _pickDeliveryPin() async {
    final existing = ref.read(defaultAddressProvider);
    final picked = await MapLocationPickerScreen.show(
      context,
      initialLatitude: existing?.latitude,
      initialLongitude: existing?.longitude,
      initialAddressLabel: existing?.estate,
    );
    if (picked == null || !mounted) return;

    final user = ref.read(authProvider).user;
    final address = DeliveryAddress(
      id: existing?.id ?? 'addr-${DateTime.now().millisecondsSinceEpoch}',
      label: picked.area,
      recipientName: existing?.recipientName ??
          (user.isSignedIn ? user.name : 'Customer'),
      phone: existing?.phone ?? (user.phone ?? ''),
      estate: picked.addressLabel,
      landmark: '${picked.distanceKm.toStringAsFixed(1)} km from Luton Pharmacy',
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
    await _loadLocationQuote(addressOverride: address);
  }

  Future<void> _loadLocationQuote({DeliveryAddress? addressOverride}) async {
    final product = ref.read(catalogProvider).findProductById(widget.productId);
    final subtotal = (product?.effectivePrice ?? 500) * _quantity;
    final address = addressOverride ?? ref.read(defaultAddressProvider);

    setState(() => _isLoadingQuote = true);
    try {
      final quote = await ref.read(ordersProvider.notifier).fetchDeliveryQuote(
            fulfilmentType: FulfilmentType.riderDelivery,
            subtotal: subtotal,
            address: address,
          );
      if (mounted) {
        setState(() {
          _doorDeliveryQuote = quote;
          _isLoadingQuote = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _doorDeliveryQuote = null;
          _isLoadingQuote = false;
        });
      }
    }
  }

  void _shareProduct(Product product) {
    final shareText =
        '${product.name} — ${formatKsh(product.effectivePrice)} at Luton Hospital Pharmacy';
    Clipboard.setData(ClipboardData(text: shareText));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Product link copied for sharing!')),
      );
  }

  void _callPharmacist() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Luton Hospital 24/7 Pharmacist Helpline: ${LutonBrandInfo.helpline} • ${LutonBrandInfo.email}',
          ),
        ),
      );
  }

  Future<void> _openVariantPicker(Product product, {bool buyNow = false}) async {
    final selection = await VariantPickerSheet.show(
      context,
      product: product,
      initialQuantity: _quantity,
      initialVariation: _selectedVariation,
    );
    if (selection == null || !mounted) return;
    setState(() {
      _quantity = selection.quantity;
      _selectedVariation = selection.variation;
    });
    _addToCart(product, buyNow: buyNow, fulfillmentMode: selection.fulfillmentMode);
  }

  void _addToCart(
    Product product, {
    bool buyNow = false,
    String fulfillmentMode = 'pickup',
  }) {
    final cartNotifier = ref.read(cartProvider.notifier);
    final chosenVar = _selectedVariation ?? product.effectiveVariations.first;

    if (!product.requiresPrescription) {
      cartNotifier.addItem(
        product,
        quantity: _quantity,
        selectedVariation: chosenVar,
        fulfillmentMode: fulfillmentMode,
      );
      if (buyNow) {
        context.push('/checkout');
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Added ${_quantity}x ${product.name} to cart'),
            action: SnackBarAction(
              label: 'View Cart',
              textColor: const Color(0xFF86EFAC),
              onPressed: () => context.push('/cart'),
            ),
          ),
        );
      return;
    }

    // Rx item flow: attach saved script or jump to Upload Rx.
    final usableSavedRx = ref
        .read(prescriptionsProvider)
        .where((rx) => rx.isUsableForCheckout)
        .toList();

    cartNotifier.addItem(
      product,
      quantity: _quantity,
      selectedVariation: chosenVar,
      fulfillmentMode: fulfillmentMode,
    );

    if (usableSavedRx.isNotEmpty) {
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: LutonColors.cardWhite,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        builder: (sheetContext) => SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Attach Prescription (Rx)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  '${_quantity}x ${product.name} added. Link a verified script or upload a new one:',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: LutonColors.inkSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                ...usableSavedRx.take(2).map(
                      (rx) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: const Icon(
                            Icons.description_rounded,
                            color: LutonColors.primaryGreen,
                          ),
                          title: Text(
                            rx.prescriptionNumber,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          subtitle: Text(
                            rx.fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: FilledButton(
                            onPressed: () {
                              cartNotifier.attachPrescription(
                                product.id,
                                rx.effectiveFileRef,
                              );
                              Navigator.of(sheetContext).pop();
                              context.push(buyNow ? '/checkout' : '/cart');
                            },
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 36),
                            ),
                            child: const Text('Attach'),
                          ),
                        ),
                      ),
                    ),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      context.push('/upload-rx');
                    },
                    icon: const Icon(Icons.document_scanner_rounded, size: 18),
                    label: const Text('Upload New Prescription'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } else {
      context.push('/upload-rx');
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final product = catalog.findProductById(widget.productId);
    if (product == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Medicine Details')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.medication_outlined,
                size: 48,
                color: LutonColors.inkMuted,
              ),
              const SizedBox(height: 10),
              const Text('Medicine not found'),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: () => context.go('/home'),
                child: const Text('Back to Home'),
              ),
            ],
          ),
        ),
      );
    }

    final gallery = product.effectiveGallery;
    final variations = product.effectiveVariations;
    final activeVariation = _selectedVariation ?? variations.first;
    final wishlist = ref.watch(wishlistProvider);
    final isWishlisted = wishlist.contains(product.id);
    final cartCount = ref.watch(cartCountProvider);
    final cartItems = ref.watch(cartProvider);
    final quantitiesById = <String, int>{
      for (final item in cartItems) item.product.id: item.quantity,
    };

    final alsoViewed = catalog.inStockProducts
        .where((p) => p.id != product.id)
        .take(6)
        .toList();

    final doorQuote = _doorDeliveryQuote;
    final pinnedAddress = ref.watch(defaultAddressProvider);
    final preferredBranch = ref.watch(appBootstrapProvider).preferredBranch;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: LutonColors.canvasGray,
        body: CustomScrollView(
          slivers: [
            // 1. Full-width Swipeable Gallery with Floating Back, Share, Search, Wishlist & 1/N Counter.
            SliverToBoxAdapter(
              child: Container(
                color: Colors.white,
                child: SafeArea(
                  bottom: false,
                  child: Stack(
                    children: [
                      SizedBox(
                        height: 270,
                        child: PageView.builder(
                          controller: _galleryController,
                          itemCount: gallery.length,
                          onPageChanged: (i) =>
                              setState(() => _galleryIndex = i),
                          itemBuilder: (context, index) => Padding(
                            padding: const EdgeInsets.fromLTRB(20, 52, 20, 24),
                            child: LutonProductImage(
                              url: gallery[index],
                              category: product.category,
                              height: 210,
                              padding: const EdgeInsets.all(8),
                              borderRadius: BorderRadius.circular(14),
                              iconSize: 28,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        left: 12,
                        child: _FloatingCircleButton(
                          icon: Icons.arrow_back_rounded,
                          tooltip: 'Back',
                          onTap: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/home');
                            }
                          },
                        ),
                      ),
                      Positioned(
                        top: 8,
                        right: 12,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _FloatingCircleButton(
                              icon: Icons.search_rounded,
                              tooltip: 'Search',
                              onTap: () => context.push('/shop'),
                            ),
                            const SizedBox(width: 8),
                            _FloatingCircleButton(
                              icon: Icons.share_outlined,
                              tooltip: 'Share',
                              onTap: () => _shareProduct(product),
                            ),
                            const SizedBox(width: 8),
                            _FloatingCircleButton(
                              icon: isWishlisted
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              iconColor: isWishlisted
                                  ? LutonColors.accentRed
                                  : LutonColors.inkPrimary,
                              tooltip: 'Wishlist',
                              onTap: () => ref
                                  .read(wishlistProvider.notifier)
                                  .toggle(product.id),
                            ),
                          ],
                        ),
                      ),
                      // Bottom-right 1/N gallery counter pill.
                      Positioned(
                        right: 16,
                        bottom: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: LutonColors.inkPrimary.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            '${_galleryIndex + 1}/${gallery.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // 2. High-Contrast Promo / Hospital Stock Banner Strip.
            SliverToBoxAdapter(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: product.hasDiscount
                        ? const [LutonColors.flashOrangeRed, LutonColors.accentRed]
                        : const [
                            LutonColors.primaryGreenDark,
                            LutonColors.primaryGreen,
                          ],
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      product.hasDiscount
                          ? Icons.flash_on_rounded
                          : Icons.verified_user_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        product.hasDiscount
                            ? 'Flash Deal • Save ${formatKsh(product.savingsAmount)} (-${product.discountPercent}%)'
                            : 'Verified Luton Hospital Pharmacy Stock',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'LUTON EXPRESS',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 3. Price Hero, Title, LUTON EXPRESS, Rating, Pack Variations.
            SliverToBoxAdapter(
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Price Hero row.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: Text(
                            formatKsh(product.effectivePrice),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                              color: LutonColors.accentRed,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        if (product.hasDiscount) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              formatKsh(product.price),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: LutonColors.inkMuted,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: LutonColors.accentRedTint,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '-${product.discountPercent}%',
                              style: const TextStyle(
                                color: LutonColors.accentRed,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Clinical Authenticity Trust Row (matching Luton website).
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: LutonColors.primaryGreenTint,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.verified_user_outlined,
                                size: 12.5,
                                color: LutonColors.primaryGreenDark,
                              ),
                              SizedBox(width: 4),
                              Text(
                                '100% Genuine',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: LutonColors.primaryGreenDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: LutonColors.canvasGray,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: LutonColors.hairline),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.shield_outlined,
                                size: 12.5,
                                color: LutonColors.primaryGreen,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'PPB ${LutonBrandInfo.licenceNumber}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: LutonColors.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Title + Brand/Category chips.
                    Text(
                      product.name,
                      style: const TextStyle(
                        fontSize: 17.5,
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                        color: LutonColors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _MetaActionChip(
                          icon: Icons.verified_outlined,
                          label: product.displayBrand,
                          bg: LutonColors.primaryGreenTint,
                          fg: LutonColors.primaryGreenDark,
                          onTap: () => context.push(
                            Uri(
                              path: '/shop',
                              queryParameters: {
                                if (product.brandId != null &&
                                    product.brandId!.isNotEmpty)
                                  'brandId': product.brandId!,
                                'brandName': product.displayBrand,
                              },
                            ).toString(),
                          ),
                        ),
                        _MetaActionChip(
                          icon: Icons.category_outlined,
                          label: product.category,
                          bg: LutonColors.canvasGray,
                          fg: LutonColors.inkSecondary,
                          onTap: () => context.push(
                            Uri(
                              path: '/shop',
                              queryParameters: {
                                'categoryName': product.category,
                              },
                            ).toString(),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: product.requiresPrescription
                                ? LutonColors.rxBadgeBg
                                : LutonColors.otcBadgeBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            product.requiresPrescription ? 'Rx Required' : 'OTC',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: product.requiresPrescription
                                  ? LutonColors.accentRed
                                  : LutonColors.primaryGreenDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Rating & Live Stock Row.
                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 18,
                          color: LutonColors.amberRating,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          product.rating.toStringAsFixed(1),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '(${product.reviewCount} verified ratings)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: LutonColors.inkMuted,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: StockStatusBadge(
                            product: product,
                            compact: false,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 22),

                    // Pack Size / Variations Selector.
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Pack Size / Variation',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: LutonColors.inkPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => _openVariantPicker(product),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                          ),
                          child: const Text('Change Qty / Mode'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: variations.map((option) {
                        final selected = option == activeVariation;
                        return ChoiceChip(
                          label: Text(option),
                          selected: selected,
                          showCheckmark: false,
                          onSelected: (_) =>
                              setState(() => _selectedVariation = option),
                          selectedColor: LutonColors.primaryGreenTint,
                          side: BorderSide(
                            color: selected
                                ? LutonColors.primaryGreen
                                : LutonColors.hairline,
                            width: selected ? 1.4 : 1,
                          ),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? LutonColors.primaryGreenDark
                                : LutonColors.inkPrimary,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),

            // 4. Live Map-Backed Delivery & Pickup Location Card (synced with Checkout & Branch).
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_rounded,
                              size: 18,
                              color: LutonColors.primaryGreen,
                            ),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Delivery & Pickup Location',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: LutonColors.inkPrimary,
                                ),
                              ),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: _pickDeliveryPin,
                              icon: const Icon(Icons.map_rounded, size: 15),
                              label: Text(
                                pinnedAddress == null
                                    ? 'Pick on Map'
                                    : 'Change Pin',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: LutonColors.primaryGreenTint,
                                foregroundColor: LutonColors.primaryGreenDark,
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        InkWell(
                          onTap: _pickDeliveryPin,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: LutonColors.canvasGray,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: LutonColors.hairline),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  pinnedAddress != null
                                      ? Icons.pin_drop_rounded
                                      : Icons.add_location_alt_outlined,
                                  size: 18,
                                  color: pinnedAddress != null
                                      ? LutonColors.accentRed
                                      : LutonColors.primaryGreen,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        pinnedAddress != null
                                            ? pinnedAddress.estate
                                            : 'Tap to pin your delivery address on the map',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: LutonColors.inkPrimary,
                                        ),
                                      ),
                                      if (pinnedAddress != null &&
                                          pinnedAddress.hasCoordinates)
                                        Text(
                                          'GPS: ${pinnedAddress.coordinatesLabel}',
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            color: LutonColors.inkMuted,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: LutonColors.inkMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        InkWell(
                          onTap: () => context.push('/region'),
                          borderRadius: BorderRadius.circular(8),
                          child: _DeliveryOptionRow(
                            icon: Icons.storefront_rounded,
                            title: 'Counter Pickup ($preferredBranch)',
                            subtitle: 'Free collection • Tap to change branch',
                            priceText: 'KES 0',
                          ),
                        ),
                        const Divider(height: 16),
                        _DeliveryOptionRow(
                          icon: Icons.two_wheeler_rounded,
                          title: pinnedAddress != null
                              ? 'Bolt Send (${pinnedAddress.label})'
                              : 'Bolt Send Delivery',
                          subtitle: _isLoadingQuote
                              ? 'Fetching live Bolt Send quote...'
                              : (doorQuote != null
                                  ? '${doorQuote.zoneLabel} • ${doorQuote.etaLabel}'
                                  : 'Pin location on map for live Bolt Send price'),
                          priceText: _isLoadingQuote
                              ? '...'
                              : (doorQuote == null
                                  ? 'Pin map'
                                  : (doorQuote.isFree
                                      ? 'FREE'
                                      : formatKsh(doorQuote.fee))),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // 5. Compliance & Clinical Specifications Card.
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (product.requiresPrescription) ...[
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: LutonColors.rxBadgeBg,
                              borderRadius: BorderRadius.circular(10),
                              border:
                                  Border.all(color: LutonColors.rxBadgeBorder),
                            ),
                            child: const Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.verified_user_outlined,
                                  color: LutonColors.accentRed,
                                  size: 18,
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Prescription-Only Medicine (Rx): Must be verified against a valid doctor\'s script by a Luton Hospital pharmacist.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: LutonColors.accentRed,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        const Text(
                          'Clinical Specifications',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _SpecRow('Manufacturer / Brand', product.displayBrand),
                        if (product.displayPackSize.isNotEmpty)
                          _SpecRow('Pack Size', product.displayPackSize),
                        if (product.sku.isNotEmpty) _SpecRow('SKU', product.sku),
                        _SpecRow(
                          'Dosage & Usage',
                          product.dosage.isNotEmpty
                              ? product.dosage
                              : 'Follow pack leaflet or pharmacist guidance.',
                        ),
                        const Divider(height: 18),
                        const Text(
                          'Description',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          product.description,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: LutonColors.inkSecondary,
                          ),
                        ),
                        const Divider(height: 18),
                        const Row(
                          children: [
                            Icon(
                              Icons.shield_outlined,
                              size: 16,
                              color: LutonColors.primaryGreen,
                            ),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '100% Authentic PPB-Licensed Stock • Sealed cold-chain quality guarantee.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: LutonColors.primaryGreenDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // 6. Ratings & Reviews Section with Verified Purchase Pill.
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'Ratings & Reviews',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: LutonColors.inkPrimary,
                              ),
                            ),
                            const Spacer(),
                            const Icon(
                              Icons.star_rounded,
                              size: 16,
                              color: LutonColors.amberRating,
                            ),
                            Text(
                              ' ${product.rating.toStringAsFixed(1)}/5 (${product.reviewCount})',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 18),
                        const _ReviewTile(
                          reviewer: 'Mary N.',
                          date: '14 Dec 2026',
                          rating: 5,
                          comment:
                              'Genuine sealed pack collected at China Centre, Ngong Road counter. Pharmacist explained dosage clearly.',
                        ),
                        const Divider(height: 16),
                        const _ReviewTile(
                          reviewer: 'Peter O.',
                          date: '08 Dec 2026',
                          rating: 5,
                          comment:
                              'Fast same-day Nairobi rider delivery and neat tamper-proof pharmacy packaging.',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // 7. Customers Also Viewed Rail (strictly in-stock).
            if (alsoViewed.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 16, bottom: 26),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14),
                        child: Text(
                          'Customers Also Viewed',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: ProductCard.uniformHeight,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          itemCount: alsoViewed.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (context, index) {
                            final item = alsoViewed[index];
                            return SizedBox(
                              width: 170,
                              child: ProductCard(
                                product: item,
                                quantityInCart: quantitiesById[item.id] ?? 0,
                                onTap: () => context.push('/product/${item.id}'),
                                onAdd: () => ref
                                    .read(cartProvider.notifier)
                                    .addItem(item),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),

        // 8. Sticky Bottom Action Bar: Home, Call Pharmacist, Cart + Add To Cart + Order Now.
        bottomNavigationBar: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 12, 12),
          decoration: const BoxDecoration(
            color: LutonColors.cardWhite,
            border: Border(top: BorderSide(color: LutonColors.hairline)),
            boxShadow: [
              BoxShadow(
                color: Color(0x0D000000),
                blurRadius: 10,
                offset: Offset(0, -2),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                _BottomIconAction(
                  icon: Icons.home_outlined,
                  label: 'Home',
                  onTap: () {
                    ref.read(activeTabProvider.notifier).select(0);
                    context.go('/home?tab=0');
                  },
                ),
                _BottomIconAction(
                  icon: Icons.call_outlined,
                  label: 'Call',
                  onTap: _callPharmacist,
                ),
                _BottomIconAction(
                  icon: Icons.shopping_cart_outlined,
                  label: 'Cart',
                  badgeCount: cartCount,
                  tooltip: 'Open Cart',
                  onTap: () => context.push('/cart'),
                ),
                const SizedBox(width: 6),
                if (product.requiresPrescription)
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: FilledButton.icon(
                        onPressed: product.isInStock
                            ? () => _addToCart(product)
                            : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: LutonColors.accentRed,
                        ),
                        icon: const Icon(
                          Icons.document_scanner_rounded,
                          size: 17,
                        ),
                        label: const Text(
                          'Attach Rx & Add',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  )
                else ...[
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: FilledButton(
                        onPressed: product.isInStock
                            ? () => _addToCart(product)
                            : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: LutonColors.primaryGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Add To Cart'),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: FilledButton(
                        onPressed: product.isInStock
                            ? () => _addToCart(product, buyNow: true)
                            : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: LutonColors.accentRed,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Order Now'),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingCircleButton extends StatelessWidget {
  const _FloatingCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconColor = LutonColors.inkPrimary,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.94),
      shape: const CircleBorder(),
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.14),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(icon, size: 19, color: iconColor),
          ),
        ),
      ),
    );
  }
}

class _MetaActionChip extends StatelessWidget {
  const _MetaActionChip({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeliveryOptionRow extends StatelessWidget {
  const _DeliveryOptionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.priceText,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String priceText;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: LutonColors.primaryGreenTint,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 18, color: LutonColors.primaryGreen),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: LutonColors.inkPrimary,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: LutonColors.inkSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          priceText,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: priceText == 'FREE' || priceText == 'KES 0'
                ? LutonColors.primaryGreen
                : LutonColors.inkPrimary,
          ),
        ),
      ],
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 124,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: LutonColors.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                color: LutonColors.inkPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({
    required this.reviewer,
    required this.date,
    required this.rating,
    required this.comment,
  });

  final String reviewer;
  final String date;
  final int rating;
  final String comment;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Row(
              children: List.generate(
                rating,
                (_) => const Icon(
                  Icons.star_rounded,
                  size: 14,
                  color: LutonColors.amberRating,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$reviewer • $date',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: LutonColors.inkMuted,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: LutonColors.otcBadgeBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Verified Purchase',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: LutonColors.primaryGreenDark,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          comment,
          style: const TextStyle(
            fontSize: 12.5,
            height: 1.4,
            color: LutonColors.inkSecondary,
          ),
        ),
      ],
    );
  }
}

class _BottomIconAction extends StatelessWidget {
  const _BottomIconAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badgeCount = 0,
    this.tooltip,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badgeCount;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final child = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, size: 21, color: LutonColors.inkSecondary),
                if (badgeCount > 0)
                  Positioned(
                    right: -7,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 0.5,
                      ),
                      constraints: const BoxConstraints(minWidth: 15),
                      decoration: BoxDecoration(
                        color: LutonColors.accentRed,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$badgeCount',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: LutonColors.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
    return tooltip != null ? Tooltip(message: tooltip!, child: child) : child;
  }
}
