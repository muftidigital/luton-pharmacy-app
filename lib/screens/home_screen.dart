import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/contact_launcher.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/brand.dart';
import '../models/category.dart';
import '../models/product.dart';
import '../providers/addresses_provider.dart';
import '../providers/app_bootstrap_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/notifications_provider.dart';
import '../providers/orders_provider.dart';
import '../widgets/delivery_location_sheet.dart';
import '../widgets/luton_assistant_sheet.dart';
import '../widgets/luton_brand_emblem.dart';
import '../widgets/luton_footer.dart';
import '../widgets/map_location_picker_sheet.dart';
import '../widgets/product_card.dart';
import '../widgets/promo_banner_carousel.dart';
import '../widgets/search_suggestions_sheet.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    required this.onNavigateToTab,
    this.onOpenDrawer,
    this.selectedCategory = 'All',
    this.onCategoryChanged,
  });

  final ValueChanged<int> onNavigateToTab;
  final VoidCallback? onOpenDrawer;
  final String selectedCategory;
  final ValueChanged<String>? onCategoryChanged;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  late String _localSelectedCategory;
  String _searchQuery = '';
  bool? _rxFilter;
  final ValueNotifier<bool> _showScrollTopFab = ValueNotifier<bool>(false);
  bool _isDetectingLocation = false;
  bool _locationPromptScheduled = false;

  @override
  void initState() {
    super.initState();
    _localSelectedCategory = widget.selectedCategory;
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final catalog = ref.read(catalogProvider);
      if (catalog.lastSyncedAt == null && !catalog.isLoading) {
        ref.read(catalogProvider.notifier).refresh();
      }
      _scheduleOneTimeLocationPrompt();
    });
  }

  void _scheduleOneTimeLocationPrompt() {
    if (_locationPromptScheduled) return;
    final bootstrap = ref.read(appBootstrapProvider);
    final defaultAddr = ref.read(defaultAddressProvider);
    if (!bootstrap.initialized ||
        bootstrap.seenLocationPrompt ||
        bootstrap.deliveryPreference.isNotEmpty ||
        defaultAddr != null) {
      return;
    }
    _locationPromptScheduled = true;
    Future<void>.delayed(const Duration(milliseconds: 1100), () {
      if (!mounted) return;
      final latestBootstrap = ref.read(appBootstrapProvider);
      final latestAddr = ref.read(defaultAddressProvider);
      if (latestBootstrap.seenLocationPrompt ||
          latestBootstrap.deliveryPreference.isNotEmpty ||
          latestAddr != null) {
        return;
      }
      ref.read(appBootstrapProvider.notifier).markLocationPromptSeen();
      DeliveryLocationSheet.show(context, isAutoPrompt: true);
    });
  }

  Future<void> _detectGpsInline() async {
    if (_isDetectingLocation) return;
    setState(() => _isDetectingLocation = true);
    try {
      final picked = await MapLocationPickerScreen.detectCurrentLocation();
      if (!mounted) return;
      final saved = ref.read(addressesProvider.notifier).saveFromPickedLocation(
            picked,
            label: 'My Current Location',
          );
      await ref
          .read(appBootstrapProvider.notifier)
          .setDeliveryPreference('delivery');
      await ref.read(appBootstrapProvider.notifier).markLocationPromptSeen();
      if (!mounted) return;
      setState(() => _isDetectingLocation = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: LutonColors.primaryGreenDark,
            content: Text(
              'Delivering to ${saved.area.isNotEmpty ? saved.area : saved.estate} (${picked.distanceKm.toStringAsFixed(1)} km from Luton Pharmacy)',
            ),
          ),
        );
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() => _isDetectingLocation = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(e.message),
            action: SnackBarAction(
              label: 'Pick on Map',
              onPressed: () => DeliveryLocationSheet.show(context),
            ),
          ),
        );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isDetectingLocation = false);
      DeliveryLocationSheet.show(context);
    }
  }

  void _onScroll() {
    final shouldShow =
        _scrollController.hasClients && _scrollController.offset > 460;
    if (shouldShow != _showScrollTopFab.value) {
      _showScrollTopFab.value = shouldShow;
    }
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedCategory != widget.selectedCategory) {
      _localSelectedCategory = widget.selectedCategory;
    }
  }

  String get _selectedCategory => widget.onCategoryChanged != null
      ? widget.selectedCategory
      : _localSelectedCategory;

  void _setSelectedCategory(String category) {
    if (widget.onCategoryChanged != null) {
      widget.onCategoryChanged!(category);
    } else {
      setState(() => _localSelectedCategory = category);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    _showScrollTopFab.dispose();
    super.dispose();
  }

  List<Product> _filterProducts(CatalogState catalog) {
    final query = _searchQuery.trim().toLowerCase();
    var departmentProducts = catalog.productsForDepartment(_selectedCategory);
    if (_rxFilter != null) {
      departmentProducts = departmentProducts
          .where((p) => p.requiresPrescription == _rxFilter)
          .toList();
    }
    return departmentProducts.where((product) {
      if (query.isEmpty) return true;
      return product.name.toLowerCase().contains(query) ||
          product.displayBrand.toLowerCase().contains(query) ||
          product.category.toLowerCase().contains(query) ||
          product.sku.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _handleRefresh() {
    return ref.read(catalogProvider.notifier).refresh(
          q: _searchQuery,
          category: _selectedCategory,
          requiresPrescription: _rxFilter,
        );
  }

  void _openShop({
    String filter = 'all',
    String? categoryId,
    String? categoryName,
    String? brandId,
    String? brandName,
    String? query,
  }) {
    final params = <String, String>{
      if (filter != 'all') 'filter': filter,
      if (categoryId != null && categoryId.isNotEmpty) 'categoryId': categoryId,
      if (categoryName != null && categoryName.isNotEmpty)
        'categoryName': categoryName,
      if (brandId != null && brandId.isNotEmpty) 'brandId': brandId,
      if (brandName != null && brandName.isNotEmpty) 'brandName': brandName,
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
    };
    final uri = Uri(
      path: '/shop',
      queryParameters: params.isEmpty ? null : params,
    );
    context.push(uri.toString());
  }

  void _openDatabaseCategory(Category category) {
    _openShop(
      categoryId: category.id,
      categoryName: category.name,
    );
  }

  void _handleAddToCart(Product product) {
    ref.read(cartProvider.notifier).addItem(product);

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(
          product.requiresPrescription
              ? '${product.name} added • Upload Rx before checkout'
              : '${product.name} added to cart',
        ),
        action: product.requiresPrescription
            ? SnackBarAction(
                label: 'Upload Rx',
                textColor: const Color(0xFFFCA5A5),
                onPressed: () => context.push('/upload-rx'),
              )
            : SnackBarAction(
                label: 'View Cart',
                textColor: const Color(0xFF86EFAC),
                onPressed: () => widget.onNavigateToTab(3),
              ),
      ),
    );
  }

  void _handleBannerTap(String? actionKey) {
    if (actionKey == null) return;
    if (actionKey == 'upload_rx') {
      context.push('/upload-rx');
      return;
    }
    if (actionKey == 'offers') {
      _openShop(filter: 'offers');
      return;
    }
    final dbCategories = ref.read(catalogProvider).categories;
    final matched = dbCategories.where(
      (c) => c.name.toLowerCase().contains(actionKey.toLowerCase()),
    );
    if (matched.isNotEmpty) {
      _openDatabaseCategory(matched.first);
    } else {
      _openShop(query: actionKey);
    }
  }

  void _showPharmacistHint() {
    LutonAssistantSheet.show(context);
  }

  /// Builds a dynamic, deduplicated shelf of [count] in-stock products using
  /// [catalog.displaySeed], prioritizing items with product photos first so
  /// every app launch and pull-to-refresh feels fresh and vibrant.
  List<Product> _buildDynamicShelf({
    required CatalogState catalog,
    required List<Product> preferredPool,
    required Set<String> usedIds,
    required int salt,
    int count = 8,
  }) {
    final allInStock = catalog.inStockProducts;
    if (allInStock.isEmpty) return const [];

    List<Product> prioritizeWithImages(List<Product> items, int s) {
      final withImg = items.where((p) => p.imageUrl.trim().isNotEmpty).toList();
      final noImg = items.where((p) => p.imageUrl.trim().isEmpty).toList();
      return [
        ...catalog.dynamicOrder(withImg, salt: s),
        ...catalog.dynamicOrder(noImg, salt: s + 7),
      ];
    }

    final selected = <Product>[];
    final localSeen = <String>{};

    void takeFrom(List<Product> pool, {required bool respectUsed}) {
      for (final p in pool) {
        if (selected.length >= count) break;
        if (localSeen.contains(p.id)) continue;
        if (respectUsed && usedIds.contains(p.id)) continue;
        selected.add(p);
        localSeen.add(p.id);
      }
    }

    // 1. Fresh unused items from this shelf's preferred pool.
    takeFrom(prioritizeWithImages(preferredPool, salt), respectUsed: true);
    // 2. Top up with fresh unused items from the full live in-stock catalog.
    if (selected.length < count) {
      takeFrom(prioritizeWithImages(allInStock, salt + 31), respectUsed: true);
    }
    // 3. If catalog is small, allow reuse so shelf stays full.
    if (selected.length < count) {
      takeFrom(prioritizeWithImages(allInStock, salt + 67), respectUsed: false);
    }

    for (final p in selected) {
      usedIds.add(p.id);
    }
    return selected;
  }

  /// Splits the main "Available Now" catalog into chunks of 6 products with
  /// crisp clinical/editorial banners interleaved between chunks so scrolling
  /// feels lively and engaging rather than an endless monotonous grid.
  List<Widget> _buildInterleavedProductSlivers({
    required BuildContext context,
    required List<Product> products,
    required Map<String, int> quantitiesById,
  }) {
    final slivers = <Widget>[];
    const chunkSize = 6;

    Widget buildGridChunk(List<Product> chunk, {bool isLast = false}) {
      return SliverPadding(
        padding: EdgeInsets.fromLTRB(14, 4, 14, isLast ? 24 : 12),
        sliver: SliverLayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.crossAxisExtent;
            final columns = width >= 960 ? 4 : (width >= 620 ? 3 : 2);
            return SliverGrid(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final product = chunk[index];
                  return ProductCard(
                    product: product,
                    quantityInCart: quantitiesById[product.id] ?? 0,
                    onTap: () => context.push('/product/${product.id}'),
                    onAdd: () => _handleAddToCart(product),
                  );
                },
                childCount: chunk.length,
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: ProductCard.uniformHeight,
              ),
            );
          },
        ),
      );
    }

    Widget buildBanner({
      required Color bgStart,
      required Color bgEnd,
      required IconData icon,
      required String badge,
      required String title,
      required String subtitle,
      required String ctaLabel,
      required VoidCallback onTap,
    }) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Ink(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [bgStart, bgEnd],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            badge,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 11.2,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        ctaLabel,
                        style: TextStyle(
                          color: bgStart,
                          fontSize: 11.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final banners = <Widget>[
      buildBanner(
        bgStart: const Color(0xFFB91C1C),
        bgEnd: const Color(0xFFDC2626),
        icon: Icons.document_scanner_rounded,
        badge: 'PRESCRIPTION DESK • PPB ${LutonBrandInfo.licenceNumber}',
        title: 'Have a Doctor\'s Prescription?',
        subtitle: 'Snap & upload in 30 seconds for 5–10 min pharmacist review.',
        ctaLabel: 'Upload Rx',
        onTap: () => context.push('/upload-rx'),
      ),
      buildBanner(
        bgStart: const Color(0xFF065F46),
        bgEnd: const Color(0xFF118B44),
        icon: Icons.two_wheeler_rounded,
        badge: 'BOLT SEND • CHINA CENTRE, NGONG ROAD',
        title: 'Live-Priced Nairobi Dispatch',
        subtitle: 'Use GPS at checkout for Bolt Send Motorbike & Car delivery.',
        ctaLabel: 'Flash Deals',
        onTap: () => context.push('/flash-sales'),
      ),
      buildBanner(
        bgStart: const Color(0xFF0F766E),
        bgEnd: const Color(0xFF0D9488),
        icon: Icons.chat_rounded,
        badge: '24/7 PHARMACIST WHATSAPP',
        title: 'Need Dosage or Alternative Advice?',
        subtitle: 'Chat directly with our licensed team on ${LutonBrandInfo.whatsappDisplay}.',
        ctaLabel: 'WhatsApp',
        onTap: () => ContactLauncher.openWhatsApp(context),
      ),
    ];

    var bannerIdx = 0;
    for (var start = 0; start < products.length; start += chunkSize) {
      final end = (start + chunkSize).clamp(0, products.length);
      final chunk = products.sublist(start, end);
      final isLast = end >= products.length;
      slivers.add(buildGridChunk(chunk, isLast: isLast));

      if (!isLast && bannerIdx < banners.length) {
        slivers.add(banners[bannerIdx]);
        bannerIdx++;
      }
    }

    return slivers;
  }

  @override
  Widget build(BuildContext context) {
    final cartItems = ref.watch(cartProvider);
    final cartCount = ref.watch(cartCountProvider);
    final catalog = ref.watch(catalogProvider);
    final bootstrap = ref.watch(appBootstrapProvider);
    final defaultAddress = ref.watch(defaultAddressProvider);
    final unreadNotifications = ref.watch(unreadNotificationCountProvider);
    final incompleteOrders = ref.watch(incompleteOrdersProvider);
    final dbCategories = catalog.categories;

    final isPickupMode = bootstrap.deliveryPreference == 'pickup';
    final hasDeliveryLocation = !isPickupMode && defaultAddress != null;
    final locationLabel = isPickupMode
        ? 'Pickup: China Centre, Ngong Rd (Free)'
        : hasDeliveryLocation
            ? 'Deliver to: ${defaultAddress.area.isNotEmpty ? defaultAddress.area : defaultAddress.estate}'
            : 'Deliver to: Set your location';
    final spotlightCategories = catalog.dynamicOrder(dbCategories, salt: 901);
    final brands = catalog.brands;

    final showMerchandisingRails = _searchQuery.trim().isEmpty &&
        _selectedCategory == 'All' &&
        _rxFilter == null;

    final rawProducts = _filterProducts(catalog);
    final products = showMerchandisingRails
        ? catalog.dynamicOrder(rawProducts, salt: 404)
        : rawProducts;

    final usedShelfIds = <String>{};
    final newArrivalsList = _buildDynamicShelf(
      catalog: catalog,
      preferredPool: catalog.newArrivals,
      usedIds: usedShelfIds,
      salt: 101,
    );
    final offersList = _buildDynamicShelf(
      catalog: catalog,
      preferredPool: catalog.offersAndPromotions,
      usedIds: usedShelfIds,
      salt: 202,
    );
    final fastSellingList = _buildDynamicShelf(
      catalog: catalog,
      preferredPool: catalog.fastSelling,
      usedIds: usedShelfIds,
      salt: 303,
    );

    final quantitiesById = <String, int>{
      for (final item in cartItems) item.product.id: item.quantity,
    };

    // Resolve live "DEVICES" DB category if present for the Home Devices banner.
    final devicesCategory = dbCategories
        .where((c) => c.name.toLowerCase().contains('device'))
        .firstOrNull;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: LutonColors.primaryGreenDark,
      ),
      child: Scaffold(
        backgroundColor: LutonColors.canvasGray,
        floatingActionButton: ValueListenableBuilder<bool>(
          valueListenable: _showScrollTopFab,
          builder: (context, showFab, _) {
            if (!showFab) return const SizedBox.shrink();
            return FloatingActionButton.small(
              onPressed: () => _scrollController.animateTo(
                0,
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutCubic,
              ),
              backgroundColor: LutonColors.primaryGreenDark,
              foregroundColor: Colors.white,
              tooltip: 'Back to top',
              child: const Icon(Icons.arrow_upward_rounded),
            );
          },
        ),
        body: Column(
          children: [
            Container(
              color: LutonColors.primaryGreenDark,
              height: MediaQuery.paddingOf(context).top,
            ),
            Expanded(
              child: RefreshIndicator(
                color: LutonColors.primaryGreen,
                onRefresh: _handleRefresh,
                child: CustomScrollView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    // 1. Deep Emerald Compliance Strip + Crisp White Luton Header.
                    SliverToBoxAdapter(
                      child: _LutonExecutiveHeader(
                        cartCount: cartCount,
                        unreadNotifications: unreadNotifications,
                        onMenuTap: widget.onOpenDrawer,
                        onUploadRxTap: () => context.push('/upload-rx'),
                        onNotificationsTap: () => context.push('/notifications'),
                        onCartTap: () => widget.onNavigateToTab(3),
                        onHelplineTap: _showPharmacistHint,
                      ),
                    ),

                    // 2. Pinned Amazon-Grade Search Bar + Live GPS / Pickup Location Selector.
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _AmazonSearchHeaderDelegate(
                        controller: _searchController,
                        locationLabel: locationLabel,
                        isPickupMode: isPickupMode,
                        hasLocation: hasDeliveryLocation || isPickupMode,
                        isDetectingGps: _isDetectingLocation,
                        hasQuery: _searchQuery.isNotEmpty,
                        onChanged: (value) =>
                            setState(() => _searchQuery = value),
                        onSubmitted: (value) {
                          if (value.trim().isNotEmpty) {
                            _openShop(query: value);
                          }
                        },
                        onSearchTap: () => SearchSuggestionsSheet.show(
                          context,
                          initialQuery: _searchQuery,
                        ),
                        onClear: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                        onUploadRxTap: () => context.push('/upload-rx'),
                        onLocationTap: () => DeliveryLocationSheet.show(context),
                        onUseGpsTap: _detectGpsInline,
                      ),
                    ),

                    // 3. Sleek Single-Row Live Database Category & Deals Ribbon (matching live website nav bar).
                    SliverToBoxAdapter(
                      child: _LiveCategoryRibbon(
                        categories: dbCategories,
                        selectedCategory: _selectedCategory,
                        onSelectAll: () => _setSelectedCategory('All'),
                        onFlashSalesTap: () => context.push('/flash-sales'),
                        onOffersTap: () => _openShop(filter: 'offers'),
                        onCategoryTap: _openDatabaseCategory,
                      ),
                    ),

                    // 3b. Urgent Resume Banner if an M-Pesa order was interrupted.
                    if (incompleteOrders.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                          child: _IncompleteOrderHomeBanner(
                            order: incompleteOrders.first,
                            onComplete: () => context.push('/checkout'),
                            onDismiss: () => ref
                                .read(incompleteOrdersProvider.notifier)
                                .dismiss(incompleteOrders.first.orderNumber),
                          ),
                        ),
                      ),

                    // 4. Editorial Hero Banner Carousel.
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: PromoBannerCarousel(
                          onBannerTap: _handleBannerTap,
                        ),
                      ),
                    ),

                    // 5. Super-App 4-Item Floating Clinical Quick-Dock.
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                        child: _ClinicalQuickDock(
                          onUploadRx: () => context.push('/upload-rx'),
                          onAskAi: () => LutonAssistantSheet.show(context),
                          onWhatsApp: () =>
                              ContactLauncher.openWhatsApp(context),
                          onCall: () => ContactLauncher.callHelpline(context),
                        ),
                      ),
                    ),

                    // 6. Top Row of Live Database Categories (e.g., ANTIINFLAMMATORY & CVS).
                    if (dbCategories.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _EditorialSectionHeader(
                                title: 'Shop by Category',
                                subtitle: catalog.isFromApi
                                    ? 'Live categories from Luton Pharmacy'
                                    : 'Browse licensed pharmacy categories',
                                actionLabel: 'See All',
                                onAction: () => widget.onNavigateToTab(1),
                              ),
                              const SizedBox(height: 10),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                child: _LiveDatabaseCategoryGrid(
                                  categories:
                                      spotlightCategories.take(2).toList(),
                                  inStockProducts: catalog.inStockProducts,
                                  onSelectCategory: _openDatabaseCategory,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // 7. Website-Matched Editorial Product Shelves with Mid-Feed Department Breaks.
                    if (showMerchandisingRails) ...[
                      // Shelf A: New Arrivals.
                      if (newArrivalsList.isNotEmpty)
                        SliverToBoxAdapter(
                          child: _EditorialProductShelf(
                            title: 'New Arrivals',
                            subtitle:
                                'Recently added pharmacy, wellness & personal care',
                            products: newArrivalsList.take(8).toList(),
                            quantitiesById: quantitiesById,
                            onSeeMore: () => _openShop(filter: 'new'),
                            onProductTap: (p) =>
                                context.push('/product/${p.id}'),
                            onAdd: _handleAddToCart,
                          ),
                        ),

                      // Shelf B: Today's Top Deals (Live Countdown Urgency Shelf).
                      if (offersList.isNotEmpty)
                        SliverToBoxAdapter(
                          child: _EditorialProductShelf(
                            title: 'Today’s Top Deals',
                            subtitle: 'Verified savings on everyday wellness & care',
                            accentColor: LutonColors.accentRed,
                            titleBadge: const _LiveDealsCountdownPill(),
                            products: offersList.take(8).toList(),
                            quantitiesById: quantitiesById,
                            onSeeMore: () => _openShop(filter: 'offers'),
                            onProductTap: (p) =>
                                context.push('/product/${p.id}'),
                            onAdd: _handleAddToCart,
                          ),
                        ),

                      // Mid-Feed Live Database Categories Break interleaved between product shelves.
                      if (spotlightCategories.length > 2)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 18, 14, 0),
                            child: _LiveDatabaseCategoryGrid(
                              categories:
                                  spotlightCategories.skip(2).take(4).toList(),
                              inStockProducts: catalog.inStockProducts,
                              onSelectCategory: _openDatabaseCategory,
                            ),
                          ),
                        ),

                      // Full-Width Dark Emerald Editorial Promo Banner (HOME DEVICES FOR LESS).
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                          child: _HomeDevicesPromoBanner(
                            onBrowseDevices: () {
                              if (devicesCategory != null) {
                                _openDatabaseCategory(devicesCategory);
                              } else {
                                _openShop(query: 'Devices');
                              }
                            },
                          ),
                        ),
                      ),

                      // Shelf C: Luton Pharmacy Essentials (Top Selling).
                      if (fastSellingList.isNotEmpty)
                        SliverToBoxAdapter(
                          child: _EditorialProductShelf(
                            title: 'Luton Pharmacy Essentials',
                            subtitle:
                                'Trusted pharmacy basics for every household',
                            products: fastSellingList.take(8).toList(),
                            quantitiesById: quantitiesById,
                            onSeeMore: () => _openShop(filter: 'fast_selling'),
                            onProductTap: (p) =>
                                context.push('/product/${p.id}'),
                            onAdd: _handleAddToCart,
                          ),
                        ),

                      // Trusted Brands Strip (Real DB Brands).
                      if (brands.isNotEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _EditorialSectionHeader(
                                  title: 'Trusted Healthcare Brands',
                                  subtitle: '100% genuine sourced stock',
                                  actionLabel: 'Shop All',
                                  onAction: () => _openShop(),
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  height: 66,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    itemCount: brands.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(width: 8),
                                    itemBuilder: (context, index) {
                                      final brand = brands[index];
                                      return _BrandChipCard(
                                        brand: brand,
                                        onTap: () => _openShop(
                                          brandId: brand.id,
                                          brandName: brand.name,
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

                    // 8. "Available Now" Section Header + OTC / Rx Filter Bar.
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 20, 14, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _selectedCategory == 'All'
                                            ? 'Available Now'
                                            : '${_formatCategoryTitle(_selectedCategory)} • In Stock',
                                        style: const TextStyle(
                                          fontSize: 16.5,
                                          fontWeight: FontWeight.w800,
                                          color: LutonColors.inkPrimary,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Explore ${products.length} genuine items currently in stock at Luton Pharmacy',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: LutonColors.inkSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => _openShop(),
                                  style: TextButton.styleFrom(
                                    foregroundColor: LutonColors.primaryGreen,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                  child: const Text(
                                    'See More',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _FilterPill(
                                    label: 'All (${products.length})',
                                    selected: _rxFilter == null,
                                    onTap: () =>
                                        setState(() => _rxFilter = null),
                                  ),
                                  const SizedBox(width: 8),
                                  _FilterPill(
                                    label: 'OTC Only',
                                    selected: _rxFilter == false,
                                    onTap: () =>
                                        setState(() => _rxFilter = false),
                                  ),
                                  const SizedBox(width: 8),
                                  _FilterPill(
                                    label: 'Rx Only',
                                    selected: _rxFilter == true,
                                    accentRed: true,
                                    onTap: () =>
                                        setState(() => _rxFilter = true),
                                  ),
                                  if (_selectedCategory != 'All' ||
                                      _searchQuery.isNotEmpty) ...[
                                    const SizedBox(width: 8),
                                    TextButton.icon(
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() {
                                          _searchQuery = '';
                                          _rxFilter = null;
                                        });
                                        _setSelectedCategory('All');
                                      },
                                      icon: const Icon(
                                        Icons.refresh_rounded,
                                        size: 15,
                                      ),
                                      label: const Text('Reset'),
                                      style: TextButton.styleFrom(
                                        foregroundColor: LutonColors.accentRed,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // 9. Dense Responsive In-Stock Product Grid (with shimmer skeleton on initial load).
                    if (catalog.isLoading && products.isEmpty)
                      const SliverToBoxAdapter(
                        child: _HomeCatalogSkeletonGrid(),
                      )
                    else if (products.isEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 40,
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.search_off_rounded,
                                size: 46,
                                color: LutonColors.inkMuted,
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'No in-stock medicines match your search',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: LutonColors.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {
                                    _searchQuery = '';
                                    _rxFilter = null;
                                  });
                                  _setSelectedCategory('All');
                                },
                                child: const Text('Reset filters'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ..._buildInterleavedProductSlivers(
                        context: context,
                        products: products,
                        quantitiesById: quantitiesById,
                      ),

                    // 10. Authentic Luton Hospital Pharmacy Clinical Footer with PPB Licence.
                    SliverToBoxAdapter(
                      child: LutonFooter(
                        onNavigateToTab: (tab) {
                          if (tab == 2) {
                            context.push('/upload-rx');
                          } else if (tab == 3) {
                            context.push('/orders');
                          } else {
                            widget.onNavigateToTab(tab);
                          }
                        },
                        onAskAiPharmacist: _showPharmacistHint,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Formats uppercase DB category names like `ANTIINFLAMMATORY` gracefully while
/// preserving crisp clinical acronyms like `CVS` and `GUT`.
String _formatCategoryTitle(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return raw;
  if (trimmed.length <= 4 && trimmed == trimmed.toUpperCase()) {
    return trimmed; // Preserve acronyms such as CVS, GUT, CNS, EAR, OTC.
  }
  if (trimmed == trimmed.toUpperCase()) {
    return trimmed
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }
  return trimmed;
}

/// Executive white brand header directly inspired by pharmacy.lutonhospital.co.ke
/// paired with a slim deep-emerald PPB licence & helpline top utility bar.
class _LutonExecutiveHeader extends StatelessWidget {
  const _LutonExecutiveHeader({
    required this.cartCount,
    required this.unreadNotifications,
    required this.onUploadRxTap,
    required this.onNotificationsTap,
    required this.onCartTap,
    required this.onHelplineTap,
    this.onMenuTap,
  });

  final int cartCount;
  final int unreadNotifications;
  final VoidCallback onUploadRxTap;
  final VoidCallback onNotificationsTap;
  final VoidCallback onCartTap;
  final VoidCallback onHelplineTap;
  final VoidCallback? onMenuTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Slim deep emerald utility bar (PPB Licence + Helpline).
        Container(
          color: LutonColors.primaryGreenDark,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          child: Row(
            children: [
              const Icon(
                Icons.verified_user_rounded,
                size: 12.5,
                color: Color(0xFF86EFAC),
              ),
              const SizedBox(width: 5),
              const Expanded(
                child: Text(
                  'PPB Licence: ${LutonBrandInfo.licenceNumber}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              InkWell(
                onTap: onHelplineTap,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.phone_in_talk_rounded,
                      size: 12,
                      color: Color(0xFF86EFAC),
                    ),
                    SizedBox(width: 4),
                    Text(
                      LutonBrandInfo.helpline,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Crisp white brand bar (Menu, Luton Logo, Brand Wordmark, Red Upload RX, Cart).
        Container(
          color: LutonColors.cardWhite,
          padding: const EdgeInsets.fromLTRB(4, 7, 10, 4),
          child: Row(
            children: [
              IconButton(
                onPressed: onMenuTap,
                tooltip: 'Open menu',
                icon: const Icon(
                  Icons.menu_rounded,
                  color: LutonColors.inkPrimary,
                  size: 24,
                ),
              ),
              const LutonBrandEmblem(size: 36, radius: 9),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Luton Hospital',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: LutonColors.primaryGreen,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        height: 1.08,
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      'PHARMACY',
                      style: TextStyle(
                        color: LutonColors.accentRed,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              Material(
                color: LutonColors.accentRed,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  onTap: onUploadRxTap,
                  borderRadius: BorderRadius.circular(8),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.upload_file_rounded,
                          color: Colors.white,
                          size: 14,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Upload RX',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                onPressed: onNotificationsTap,
                tooltip: 'Notification Centre',
                visualDensity: VisualDensity.compact,
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: LutonColors.hairline,
                          width: 0.8,
                        ),
                      ),
                      child: const Icon(
                        Icons.notifications_none_rounded,
                        color: LutonColors.inkPrimary,
                        size: 19,
                      ),
                    ),
                    if (unreadNotifications > 0)
                      Positioned(
                        right: -3,
                        top: -3,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4.5,
                            vertical: 1,
                          ),
                          constraints: const BoxConstraints(minWidth: 16),
                          decoration: BoxDecoration(
                            color: LutonColors.accentRed,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white, width: 1.3),
                          ),
                          child: Text(
                            unreadNotifications > 9
                                ? '9+'
                                : '$unreadNotifications',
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
              ),
              IconButton(
                onPressed: onCartTap,
                tooltip: 'Open Cart',
                visualDensity: VisualDensity.compact,
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: LutonColors.primaryGreenTint,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: LutonColors.otcBadgeBorder,
                          width: 0.8,
                        ),
                      ),
                      child: const Icon(
                        Icons.shopping_cart_outlined,
                        color: LutonColors.primaryGreenDark,
                        size: 18,
                      ),
                    ),
                    if (cartCount > 0)
                      Positioned(
                        right: -4,
                        top: -4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          constraints: const BoxConstraints(minWidth: 18),
                          decoration: BoxDecoration(
                            color: LutonColors.accentRed,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white, width: 1.4),
                          ),
                          child: Text(
                            cartCount > 99 ? '99+' : '$cartCount',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Pinned white Amazon/Luton search header with green submit button + delivery branch row.
class _AmazonSearchHeaderDelegate extends SliverPersistentHeaderDelegate {
  _AmazonSearchHeaderDelegate({
    required this.controller,
    required this.locationLabel,
    required this.isPickupMode,
    required this.hasLocation,
    required this.isDetectingGps,
    required this.hasQuery,
    required this.onChanged,
    required this.onSubmitted,
    required this.onSearchTap,
    required this.onClear,
    required this.onUploadRxTap,
    required this.onLocationTap,
    required this.onUseGpsTap,
  });

  final TextEditingController controller;
  final String locationLabel;
  final bool isPickupMode;
  final bool hasLocation;
  final bool isDetectingGps;
  final bool hasQuery;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onSearchTap;
  final VoidCallback onClear;
  final VoidCallback onUploadRxTap;
  final VoidCallback onLocationTap;
  final VoidCallback onUseGpsTap;

  @override
  double get minExtent => 86;

  @override
  double get maxExtent => 86;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: LutonColors.cardWhite,
        border: const Border(
          bottom: BorderSide(color: LutonColors.hairline, width: 1),
        ),
        boxShadow: overlapsContent
            ? const [
                BoxShadow(
                  color: Color(0x0F0F172A),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ]
            : null,
      ),
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      child: Column(
        children: [
          Container(
            height: 42,
            decoration: BoxDecoration(
              color: LutonColors.canvasGray,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFD1D5DB)),
            ),
            child: Row(
              children: [
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: controller,
                    readOnly: true,
                    onTap: onSearchTap,
                    onChanged: onChanged,
                    onSubmitted: onSubmitted,
                    textInputAction: TextInputAction.search,
                    style: const TextStyle(
                      fontSize: 13.2,
                      color: LutonColors.inkPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Search medicines, symptoms, alternatives...',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 9),
                    ),
                  ),
                ),
                if (hasQuery)
                  IconButton(
                    onPressed: onClear,
                    icon: const Icon(Icons.close_rounded, size: 17),
                    color: LutonColors.inkMuted,
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Clear search',
                  ),
                IconButton(
                  onPressed: onUploadRxTap,
                  tooltip: 'Scan Rx',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.camera_alt_outlined,
                    size: 18,
                    color: LutonColors.inkSecondary,
                  ),
                ),
                InkWell(
                  onTap: onSearchTap,
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(9),
                  ),
                  child: Container(
                    height: 42,
                    width: 44,
                    decoration: const BoxDecoration(
                      color: LutonColors.primaryGreen,
                      borderRadius: BorderRadius.horizontal(
                        right: Radius.circular(9),
                      ),
                    ),
                    child: const Icon(
                      Icons.search_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onLocationTap,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Icon(
                          isPickupMode
                              ? Icons.storefront_rounded
                              : Icons.location_on_rounded,
                          size: 14.5,
                          color: LutonColors.primaryGreen,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            locationLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: LutonColors.inkPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (!hasLocation)
                Material(
                  color: LutonColors.primaryGreenTint,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: isDetectingGps ? null : onUseGpsTap,
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3.5,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isDetectingGps)
                            const SizedBox(
                              width: 11,
                              height: 11,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.8,
                                color: LutonColors.primaryGreenDark,
                              ),
                            )
                          else
                            const Icon(
                              Icons.my_location_rounded,
                              size: 12,
                              color: LutonColors.primaryGreenDark,
                            ),
                          const SizedBox(width: 4),
                          Text(
                            isDetectingGps ? 'Locating...' : 'Use GPS',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: LutonColors.primaryGreenDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                InkWell(
                  onTap: onLocationTap,
                  borderRadius: BorderRadius.circular(6),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Change',
                        style: TextStyle(
                          fontSize: 11.2,
                          fontWeight: FontWeight.w700,
                          color: LutonColors.primaryGreen,
                        ),
                      ),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 15,
                        color: LutonColors.primaryGreen,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _AmazonSearchHeaderDelegate oldDelegate) {
    return oldDelegate.hasQuery != hasQuery ||
        oldDelegate.locationLabel != locationLabel ||
        oldDelegate.isPickupMode != isPickupMode ||
        oldDelegate.hasLocation != hasLocation ||
        oldDelegate.isDetectingGps != isDetectingGps ||
        oldDelegate.controller != controller;
  }
}

/// Sleek single-row horizontal navigation ribbon directly replicating the
/// clean category/promo bar on pharmacy.lutonhospital.co.ke (replacing the
/// bulky 6-box menu).
class _LiveCategoryRibbon extends StatelessWidget {
  const _LiveCategoryRibbon({
    required this.categories,
    required this.selectedCategory,
    required this.onSelectAll,
    required this.onFlashSalesTap,
    required this.onOffersTap,
    required this.onCategoryTap,
  });

  final List<Category> categories;
  final String selectedCategory;
  final VoidCallback onSelectAll;
  final VoidCallback onFlashSalesTap;
  final VoidCallback onOffersTap;
  final ValueChanged<Category> onCategoryTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: LutonColors.cardWhite,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SizedBox(
        height: 34,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          children: [
            _RibbonChip(
              icon: Icons.flash_on_rounded,
              label: 'Flash Sales',
              fg: LutonColors.accentRed,
              bg: LutonColors.accentRedTint,
              border: LutonColors.rxBadgeBorder,
              onTap: onFlashSalesTap,
            ),
            const SizedBox(width: 7),
            _RibbonChip(
              icon: Icons.local_offer_outlined,
              label: 'Offers',
              fg: LutonColors.primaryGreenDark,
              bg: LutonColors.primaryGreenTint,
              border: LutonColors.otcBadgeBorder,
              onTap: onOffersTap,
            ),
            const SizedBox(width: 7),
            for (final cat in categories) ...[
              _RibbonChip(
                icon: _categoryMeta(cat).icon,
                label: _formatCategoryTitle(cat.name),
                fg: selectedCategory == cat.name
                    ? Colors.white
                    : LutonColors.inkPrimary,
                bg: selectedCategory == cat.name
                    ? LutonColors.primaryGreen
                    : LutonColors.canvasGray,
                border: selectedCategory == cat.name
                    ? LutonColors.primaryGreen
                    : LutonColors.hairline,
                onTap: () => onCategoryTap(cat),
              ),
              const SizedBox(width: 7),
            ],
            if (selectedCategory != 'All')
              _RibbonChip(
                icon: Icons.apps_rounded,
                label: 'All',
                fg: LutonColors.inkSecondary,
                bg: LutonColors.canvasGray,
                border: LutonColors.hairline,
                onTap: onSelectAll,
              ),
          ],
        ),
      ),
    );
  }
}

class _RibbonChip extends StatelessWidget {
  const _RibbonChip({
    required this.icon,
    required this.label,
    required this.fg,
    required this.bg,
    required this.border,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color fg;
  final Color bg;
  final Color border;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: border),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13.5, color: fg),
              const SizedBox(width: 4.5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClinicalQuickDock extends StatelessWidget {
  const _ClinicalQuickDock({
    required this.onUploadRx,
    required this.onAskAi,
    required this.onWhatsApp,
    required this.onCall,
  });

  final VoidCallback onUploadRx;
  final VoidCallback onAskAi;
  final VoidCallback onWhatsApp;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: LutonColors.hairline),
          boxShadow: const [
            BoxShadow(
              color: Color(0x090F172A),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            _DockActionItem(
              icon: Icons.upload_file_rounded,
              iconBg: const Color(0xFFFEF2F2),
              iconColor: LutonColors.accentRed,
              label: 'Upload Rx',
              sublabel: '5–10m review',
              onTap: onUploadRx,
            ),
            _DockActionItem(
              icon: Icons.auto_awesome_rounded,
              iconBg: LutonColors.primaryGreenTint,
              iconColor: LutonColors.primaryGreenDark,
              label: 'Ask AI',
              sublabel: 'Find meds',
              onTap: onAskAi,
            ),
            _DockActionItem(
              icon: Icons.chat_rounded,
              iconBg: const Color(0xFFDCFCE7),
              iconColor: const Color(0xFF15803D),
              label: 'WhatsApp',
              sublabel: '0726 510 000',
              onTap: onWhatsApp,
            ),
            _DockActionItem(
              icon: Icons.call_rounded,
              iconBg: const Color(0xFFEFF6FF),
              iconColor: const Color(0xFF1D4ED8),
              label: 'Call 24/7',
              sublabel: 'Pharmacist',
              onTap: onCall,
            ),
          ],
        ),
      ),
    );
  }
}

class _DockActionItem extends StatelessWidget {
  const _DockActionItem({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.sublabel,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String sublabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.2,
                  fontWeight: FontWeight.w800,
                  color: LutonColors.inkPrimary,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                sublabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9.2,
                  fontWeight: FontWeight.w600,
                  color: LutonColors.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IncompleteOrderHomeBanner extends StatelessWidget {
  const _IncompleteOrderHomeBanner({
    required this.order,
    required this.onComplete,
    required this.onDismiss,
  });

  final IncompleteOrder order;
  final VoidCallback onComplete;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFFFBEB),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: const BorderSide(color: Color(0xFFFCD34D)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(
                Icons.pending_actions_rounded,
                size: 18,
                color: Color(0xFFB45309),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Finish M-Pesa Payment • ${formatKsh(order.total)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: LutonColors.inkPrimary,
                    ),
                  ),
                  Text(
                    'Order #${order.orderNumber} is waiting in your cart',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.8,
                      color: LutonColors.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            FilledButton(
              onPressed: onComplete,
              style: FilledButton.styleFrom(
                backgroundColor: LutonColors.primaryGreen,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Pay Now',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              onPressed: onDismiss,
              icon: const Icon(Icons.close_rounded, size: 16),
              color: LutonColors.inkMuted,
              visualDensity: VisualDensity.compact,
              tooltip: 'Dismiss',
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveDealsCountdownPill extends StatefulWidget {
  const _LiveDealsCountdownPill();

  @override
  State<_LiveDealsCountdownPill> createState() =>
      _LiveDealsCountdownPillState();
}

class _LiveDealsCountdownPillState extends State<_LiveDealsCountdownPill> {
  Timer? _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = _timeUntilMidnight();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _remaining = _timeUntilMidnight());
    });
  }

  Duration _timeUntilMidnight() {
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    return midnight.difference(now);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = _remaining.inHours.toString().padLeft(2, '0');
    final m = (_remaining.inMinutes % 60).toString().padLeft(2, '0');
    final s = (_remaining.inSeconds % 60).toString().padLeft(2, '0');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.bolt_rounded,
            size: 11,
            color: LutonColors.accentRed,
          ),
          const SizedBox(width: 2),
          Text(
            '$h:$m:$s',
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: LutonColors.accentRed,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeCatalogSkeletonGrid extends StatelessWidget {
  const _HomeCatalogSkeletonGrid();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
      child: GridView.builder(
        padding: EdgeInsets.zero,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 4,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          mainAxisExtent: 250,
        ),
        itemBuilder: (_, _) => Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: LutonColors.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 116,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                height: 12,
                width: 90,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 7),
              Container(
                height: 14,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const Spacer(),
              Container(
                height: 30,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Maps any live database category (name/slug) to tailored clinical visual
/// metadata (icon, subtitle, emerald gradient) so new backend categories
/// automatically look bespoke and cohesive.
({IconData icon, String subtitle, List<Color> gradient}) _categoryMeta(
  Category category, [
  int index = 0,
]) {
  final key = '${category.name} ${category.slug}'.toLowerCase();

  if (key.contains('antiinflam') ||
      key.contains('pain') ||
      key.contains('analges')) {
    return (
      icon: Icons.healing_rounded,
      subtitle: 'Pain & inflammation relief',
      gradient: const [Color(0xFF073B20), Color(0xFF147D41)],
    );
  }
  if (key.contains('cvs') || key.contains('cardio') || key.contains('heart')) {
    return (
      icon: Icons.monitor_heart_rounded,
      subtitle: 'Heart & cardiovascular care',
      gradient: const [Color(0xFF0A4329), Color(0xFF198754)],
    );
  }
  if (key.contains('device') ||
      key.contains('diagnostic') ||
      key.contains('monitor')) {
    return (
      icon: Icons.medical_services_rounded,
      subtitle: 'Home healthcare equipment',
      gradient: const [Color(0xFF083D32), Color(0xFF0F766E)],
    );
  }
  if (key.contains('gut') ||
      key.contains('gastro') ||
      key.contains('digest') ||
      key.contains('stomach')) {
    return (
      icon: Icons.health_and_safety_rounded,
      subtitle: 'Digestive & gut wellness',
      gradient: const [Color(0xFF0D3B2E), Color(0xFF1E5E46)],
    );
  }
  if (key.contains('baby') || key.contains('mother') || key.contains('matern')) {
    return (
      icon: Icons.child_friendly_rounded,
      subtitle: 'Mother & baby pharmacy',
      gradient: const [Color(0xFF0B4F2C), Color(0xFF16A34A)],
    );
  }
  if (key.contains('vitamin') ||
      key.contains('supplement') ||
      key.contains('wellness')) {
    return (
      icon: Icons.wb_sunny_rounded,
      subtitle: 'Daily immunity & vitality',
      gradient: const [Color(0xFF084225), Color(0xFF15803D)],
    );
  }
  if (key.contains('antibiot') || key.contains('antiinfect')) {
    return (
      icon: Icons.vaccines_rounded,
      subtitle: 'Infection & prescription care',
      gradient: const [Color(0xFF0A3A28), Color(0xFF146C43)],
    );
  }
  if (key.contains('allerg') || key.contains('antihist') || key.contains('respir')) {
    return (
      icon: Icons.air_rounded,
      subtitle: 'Allergy & sinus relief',
      gradient: const [Color(0xFF073B30), Color(0xFF0D7A63)],
    );
  }
  if (key.contains('skin') ||
      key.contains('derm') ||
      key.contains('personal') ||
      key.contains('hygiene')) {
    return (
      icon: Icons.clean_hands_rounded,
      subtitle: 'Skincare & daily hygiene',
      gradient: const [Color(0xFF0A402A), Color(0xFF168049)],
    );
  }

  const palettes = [
    [Color(0xFF073B20), Color(0xFF147D41)],
    [Color(0xFF0A4329), Color(0xFF198754)],
    [Color(0xFF083D32), Color(0xFF0F766E)],
    [Color(0xFF0D3B2E), Color(0xFF1E5E46)],
  ];
  return (
    icon: Icons.local_pharmacy_rounded,
    subtitle: category.description.isNotEmpty
        ? category.description
        : 'Genuine Luton pharmacy care',
    gradient: palettes[index % palettes.length],
  );
}

/// Dynamic 2-column Dark-Emerald Editorial Department Showcase powered 100% by
/// the connected database categories (`GET /api/v1/categories`).
class _LiveDatabaseCategoryGrid extends StatelessWidget {
  const _LiveDatabaseCategoryGrid({
    required this.categories,
    required this.inStockProducts,
    required this.onSelectCategory,
  });

  final List<Category> categories;
  final List<Product> inStockProducts;
  final ValueChanged<Category> onSelectCategory;

  @override
  Widget build(BuildContext context) {
    final visible = categories.take(6).toList();

    return GridView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: visible.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.92,
      ),
      itemBuilder: (context, index) {
        final category = visible[index];
        final meta = _categoryMeta(category, index);
        final itemCount = inStockProducts
            .where(
              (p) =>
                  p.categoryId == category.id ||
                  p.category.toLowerCase() == category.name.toLowerCase(),
            )
            .length;
        final hasImage =
            category.imageUrl != null && category.imageUrl!.trim().isNotEmpty;

        return Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onSelectCategory(category),
            child: Ink(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: meta.gradient,
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: meta.gradient.first.withValues(alpha: 0.18),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasImage)
                    Positioned.fill(
                      child: Opacity(
                        opacity: 0.24,
                        child: Image.network(
                          category.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  Positioned(
                    right: -10,
                    bottom: -12,
                    child: Icon(
                      meta.icon,
                      size: 66,
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6.5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                itemCount > 0 ? '$itemCount items' : 'Explore',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                meta.icon,
                                size: 13.5,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              category.name.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.8,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                            Text(
                              meta.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.84),
                                fontSize: 9.8,
                                fontWeight: FontWeight.w500,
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
        );
      },
    );
  }
}

/// Full-width dark clinical banner matching "UPGRADE YOUR CARE / HOME DEVICES FOR LESS".
class _HomeDevicesPromoBanner extends StatelessWidget {
  const _HomeDevicesPromoBanner({required this.onBrowseDevices});

  final VoidCallback onBrowseDevices;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onBrowseDevices,
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Color(0xFF073B20),
                Color(0xFF0E5A35),
                Color(0xFF1F4E46),
              ],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -12,
                top: -12,
                child: Icon(
                  Icons.bloodtype_outlined,
                  size: 104,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'UPGRADE YOUR CARE',
                            style: TextStyle(
                              color: Color(0xFF86EFAC),
                              fontSize: 9.8,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'HOME DEVICES FOR LESS',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Thermometers, BP monitors, glucometers & first-aid kits.',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: LutonColors.accentRed,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Browse',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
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
    );
  }
}

/// Crisp white editorial horizontal shelf matching the live website's clean
/// product sections (`New Arrivals`, `Fresh Wellness Care`, `Luton Pharmacy Essentials`).
class _EditorialProductShelf extends StatelessWidget {
  const _EditorialProductShelf({
    required this.title,
    required this.subtitle,
    required this.products,
    required this.quantitiesById,
    required this.onSeeMore,
    required this.onProductTap,
    required this.onAdd,
    this.accentColor = LutonColors.primaryGreen,
    this.titleBadge,
  });

  final String title;
  final String subtitle;
  final List<Product> products;
  final Map<String, int> quantitiesById;
  final VoidCallback onSeeMore;
  final ValueChanged<Product> onProductTap;
  final ValueChanged<Product> onAdd;
  final Color accentColor;
  final Widget? titleBadge;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _EditorialSectionHeader(
              title: title,
              subtitle: subtitle,
              actionLabel: 'See More',
              accentColor: accentColor,
              titleBadge: titleBadge,
              onAction: onSeeMore,
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: ProductCard.uniformHeight,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final availWidth = constraints.maxWidth;
                  final cardWidth = availWidth >= 900
                      ? ((availWidth - 28 - 40) / 5).clamp(176.0, 210.0)
                      : (availWidth >= 600
                          ? ((availWidth - 28 - 20) / 3).clamp(172.0, 206.0)
                          : 172.0);
                  return ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    itemCount: products.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final product = products[index];
                      return SizedBox(
                        width: cardWidth,
                        child: ProductCard(
                          product: product,
                          quantityInCart: quantitiesById[product.id] ?? 0,
                          onTap: () => onProductTap(product),
                          onAdd: () => onAdd(product),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditorialSectionHeader extends StatelessWidget {
  const _EditorialSectionHeader({
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
    this.accentColor = LutonColors.primaryGreen,
    this.titleBadge,
  });

  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;
  final Color accentColor;
  final Widget? titleBadge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 3.5,
            height: 28,
            decoration: BoxDecoration(
              color: accentColor,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: LutonColors.inkPrimary,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    if (titleBadge != null) ...[
                      const SizedBox(width: 7),
                      titleBadge!,
                    ],
                  ],
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: LutonColors.inkMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: LutonColors.primaryGreen,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  actionLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(Icons.arrow_forward_ios_rounded, size: 11),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandChipCard extends StatelessWidget {
  const _BrandChipCard({
    required this.brand,
    required this.onTap,
  });

  final Brand brand;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: LutonColors.cardWhite,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: LutonColors.hairline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: LutonColors.primaryGreenTint,
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: Text(
                  brand.name.isNotEmpty
                      ? brand.name.substring(0, 1).toUpperCase()
                      : 'L',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: LutonColors.primaryGreenDark,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    brand.name,
                    style: const TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w800,
                      color: LutonColors.inkPrimary,
                    ),
                  ),
                  Text(
                    brand.productCount > 0
                        ? '${brand.productCount} products'
                        : 'Shop brand',
                    style: const TextStyle(
                      fontSize: 10,
                      color: LutonColors.inkMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.accentRed = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool accentRed;

  @override
  Widget build(BuildContext context) {
    final activeBg =
        accentRed ? LutonColors.accentRed : LutonColors.primaryGreen;
    return Material(
      color: selected ? activeBg : LutonColors.cardWhite,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? activeBg : LutonColors.hairline,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.8,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : LutonColors.inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
