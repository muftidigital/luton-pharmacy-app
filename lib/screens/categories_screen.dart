import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme.dart';
import '../models/category.dart';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../widgets/product_card.dart';
import '../widgets/search_suggestions_sheet.dart';

enum _BrowseSection { categories, brands }

enum _RxFilterMode { all, otcOnly, rxOnly }

enum _SortOption {
  popular('Popular'),
  priceLow('Price: Low to High'),
  priceHigh('Price: High to Low'),
  topRated('Top Rated'),
  biggestDiscount('Biggest Discount');

  const _SortOption(this.label);
  final String label;
}

class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  _BrowseSection _section = _BrowseSection.categories;
  String _selectedCategory = 'All';
  _RxFilterMode _rxFilter = _RxFilterMode.all;
  _SortOption _sortOption = _SortOption.popular;

  // Live API cache for individual category taps so products beyond initial page load cleanly.
  final Map<String, List<Product>> _remoteCategoryProducts = {};
  bool _loadingCategory = false;

  Future<void> _selectCategory(String categoryName, Category? categoryObj) async {
    setState(() => _selectedCategory = categoryName);
    if (categoryObj == null || categoryName == 'All') return;
    if (_remoteCategoryProducts.containsKey(categoryObj.id)) return;

    setState(() => _loadingCategory = true);
    try {
      final repo = ref.read(catalogRepositoryProvider);
      final result = await repo.fetchProducts(categoryId: categoryObj.id);
      if (!mounted) return;
      final inStock = result.data.where((p) => p.stockQty > 0).toList();
      setState(() {
        _remoteCategoryProducts[categoryObj.id] = inStock;
        _loadingCategory = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingCategory = false);
    }
  }

  List<Product> _filterProducts(CatalogState catalog, Category? activeCategory) {
    List<Product> items;
    if (_selectedCategory == 'All') {
      items = catalog.inStockProducts;
    } else {
      final localMatches = catalog.productsForDepartment(_selectedCategory);
      final remoteMatches = activeCategory != null
          ? (_remoteCategoryProducts[activeCategory.id] ?? const <Product>[])
          : const <Product>[];

      if (remoteMatches.isNotEmpty) {
        final mergedById = <String, Product>{
          for (final p in localMatches) p.id: p,
          for (final p in remoteMatches) p.id: p,
        };
        items = mergedById.values.toList();
      } else {
        items = localMatches;
      }
    }

    if (_rxFilter == _RxFilterMode.otcOnly) {
      items = items.where((p) => !p.requiresPrescription).toList();
    } else if (_rxFilter == _RxFilterMode.rxOnly) {
      items = items.where((p) => p.requiresPrescription).toList();
    }

    final sorted = List<Product>.from(items);
    switch (_sortOption) {
      case _SortOption.popular:
        sorted.sort((a, b) => b.reviewCount.compareTo(a.reviewCount));
      case _SortOption.priceLow:
        sorted.sort((a, b) => a.effectivePrice.compareTo(b.effectivePrice));
      case _SortOption.priceHigh:
        sorted.sort((a, b) => b.effectivePrice.compareTo(a.effectivePrice));
      case _SortOption.topRated:
        sorted.sort((a, b) => b.rating.compareTo(a.rating));
      case _SortOption.biggestDiscount:
        sorted.sort((a, b) => b.discountPercent.compareTo(a.discountPercent));
    }
    return sorted;
  }

  Future<void> _handleRefresh() async {
    _remoteCategoryProducts.clear();
    final rxBool = switch (_rxFilter) {
      _RxFilterMode.all => null,
      _RxFilterMode.otcOnly => false,
      _RxFilterMode.rxOnly => true,
    };
    await ref.read(catalogProvider.notifier).refresh(
          category: _selectedCategory,
          requiresPrescription: rxBool,
        );
  }

  void _openSortSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: LutonColors.hairline,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Sort Medicines By',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: LutonColors.inkPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                ..._SortOption.values.map((option) {
                  final selected = option == _sortOption;
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: selected
                          ? LutonColors.primaryGreen
                          : LutonColors.inkMuted,
                    ),
                    title: Text(
                      option.label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected
                            ? LutonColors.primaryGreenDark
                            : LutonColors.inkPrimary,
                      ),
                    ),
                    onTap: () {
                      setState(() => _sortOption = option);
                      Navigator.of(sheetContext).pop();
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  void _handleAddToCart(Product product) {
    ref.read(cartProvider.notifier).addItem(product);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            product.requiresPrescription
                ? '${product.name} added • Upload Rx before checkout'
                : '${product.name} added to cart',
          ),
          action: SnackBarAction(
            label: 'Cart',
            textColor: const Color(0xFF86EFAC),
            onPressed: () => context.push('/cart'),
          ),
        ),
      );
  }

  /// Combines `/api/v1/categories` with any distinct product category names
  /// present in live products so shoppers see all available categories cleanly.
  List<({String name, Category? categoryObj, int localCount})> _buildCategoryList(
    CatalogState catalog,
  ) {
    final entries = <({String name, Category? categoryObj, int localCount})>[
      (
        name: 'All',
        categoryObj: null,
        localCount: catalog.inStockProducts.length,
      ),
    ];
    final seenLower = <String>{'all'};

    for (final cat in catalog.categories) {
      final clean = cat.name.trim();
      if (clean.isEmpty || seenLower.contains(clean.toLowerCase())) continue;
      seenLower.add(clean.toLowerCase());
      final count = catalog.productsForDepartment(clean).length;
      entries.add((name: clean, categoryObj: cat, localCount: count));
    }

    // Also include any product-level category labels not returned by /categories
    for (final p in catalog.inStockProducts) {
      final clean = p.category.trim();
      if (clean.isEmpty ||
          clean.toLowerCase() == 'pharmacy' ||
          clean.toLowerCase() == 'general' ||
          Product.isPurelyNumeric(clean) ||
          seenLower.contains(clean.toLowerCase())) {
        continue;
      }
      seenLower.add(clean.toLowerCase());
      final count = catalog.productsForDepartment(clean).length;
      entries.add((name: clean, categoryObj: null, localCount: count));
    }

    return entries;
  }

  /// Combines `/api/v1/brands` with real distinct brands inferred from products
  /// so the Brands tab is always rich and browsable.
  List<({String id, String name, int count})> _buildBrandsList(
    CatalogState catalog,
  ) {
    final out = <({String id, String name, int count})>[];
    final seen = <String>{};

    for (final b in catalog.brands) {
      final clean = b.name.trim();
      if (clean.isEmpty || Product.isPurelyNumeric(clean)) continue;
      seen.add(clean.toLowerCase());
      final count = catalog.inStockProducts
          .where((p) =>
              p.brandId == b.id ||
              p.brand.toLowerCase() == clean.toLowerCase())
          .length;
      out.add((id: b.id, name: clean, count: count > 0 ? count : b.productCount));
    }

    // Derive brand groups from product names/brands when API /brands is empty.
    if (out.isEmpty) {
      final counts = <String, int>{};
      for (final p in catalog.inStockProducts) {
        final b = p.displayBrand.trim();
        if (b.isNotEmpty && b != 'Luton Hospital Pharmacy') {
          counts[b] = (counts[b] ?? 0) + 1;
        } else {
          // Group by leading manufacturer/brand token from product name (e.g., PANADOL, CERAVE, PREGNACARE)
          final firstWord = p.name.trim().split(RegExp(r'\s+')).first;
          if (firstWord.length >= 3 && !Product.isPurelyNumeric(firstWord)) {
            final label = firstWord[0].toUpperCase() +
                firstWord.substring(1).toLowerCase();
            counts[label] = (counts[label] ?? 0) + 1;
          }
        }
      }
      final sorted = counts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      for (final e in sorted.take(24)) {
        if (seen.add(e.key.toLowerCase())) {
          out.add((id: '', name: e.key, count: e.value));
        }
      }
    }

    return out;
  }

  @override
  Widget build(BuildContext context) {
    final cartItems = ref.watch(cartProvider);
    final cartCount = ref.watch(cartCountProvider);
    final catalog = ref.watch(catalogProvider);
    final categoryList = _buildCategoryList(catalog);
    final brandsList = _buildBrandsList(catalog);

    if (!categoryList.any((e) => e.name == _selectedCategory)) {
      _selectedCategory = 'All';
    }
    final activeEntry = categoryList.firstWhere(
      (e) => e.name == _selectedCategory,
      orElse: () => categoryList.first,
    );
    final quantitiesById = <String, int>{
      for (final item in cartItems) item.product.id: item.quantity,
    };
    final products = _filterProducts(catalog, activeEntry.categoryObj);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F4),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: LutonColors.inkPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 54,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: LutonColors.hairline),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Categories & Brands',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkPrimary,
              ),
            ),
            Text(
              'Genuine in-stock medicines from Luton Pharmacy',
              style: TextStyle(
                fontSize: 10.5,
                color: LutonColors.primaryGreenDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => SearchSuggestionsSheet.show(context),
            tooltip: 'Search medicines & alternatives',
            icon: const Icon(
              Icons.search_rounded,
              size: 22,
              color: LutonColors.inkPrimary,
            ),
          ),
          IconButton(
            onPressed: () => context.push('/cart'),
            tooltip: 'Open Cart',
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(
                  Icons.shopping_bag_outlined,
                  size: 21,
                  color: LutonColors.inkPrimary,
                ),
                if (cartCount > 0)
                  Positioned(
                    right: -5,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      constraints: const BoxConstraints(minWidth: 16),
                      decoration: BoxDecoration(
                        color: LutonColors.accentRed,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$cartCount',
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
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Top Segmented Switcher: Categories | Brands
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F6F4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _ModePill(
                      label: 'Categories (${categoryList.length - 1})',
                      icon: Icons.category_outlined,
                      selected: _section == _BrowseSection.categories,
                      onTap: () =>
                          setState(() => _section = _BrowseSection.categories),
                    ),
                  ),
                  Expanded(
                    child: _ModePill(
                      label: 'Brands (${brandsList.length})',
                      icon: Icons.verified_outlined,
                      selected: _section == _BrowseSection.brands,
                      onTap: () =>
                          setState(() => _section = _BrowseSection.brands),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1, color: LutonColors.hairline),

          Expanded(
            child: _section == _BrowseSection.brands
                ? _buildBrandsGrid(brandsList)
                : Row(
                    children: [
                      // Left Vertical Category Rail
                      Container(
                        width: 102,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          border: Border(
                            right: BorderSide(color: LutonColors.hairline),
                          ),
                        ),
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          itemCount: categoryList.length,
                          itemBuilder: (context, index) {
                            final item = categoryList[index];
                            final selected = item.name == _selectedCategory;
                            return InkWell(
                              onTap: () => _selectCategory(
                                item.name,
                                item.categoryObj,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? LutonColors.primaryGreenTint
                                      : Colors.white,
                                  border: Border(
                                    left: BorderSide(
                                      color: selected
                                          ? LutonColors.primaryGreen
                                          : Colors.transparent,
                                      width: 3.5,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _iconForCategory(item.name),
                                      size: 20,
                                      color: selected
                                          ? LutonColors.primaryGreenDark
                                          : LutonColors.inkSecondary,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      item.name,
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.2,
                                        height: 1.15,
                                        fontWeight: selected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: selected
                                            ? LutonColors.primaryGreenDark
                                            : LutonColors.inkSecondary,
                                      ),
                                    ),
                                    if (item.localCount > 0) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        '${item.localCount}',
                                        style: TextStyle(
                                          fontSize: 9.2,
                                          fontWeight: FontWeight.w700,
                                          color: selected
                                              ? LutonColors.primaryGreen
                                              : LutonColors.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                      // Right Detail Pane with Products
                      Expanded(
                        child: RefreshIndicator(
                          color: LutonColors.primaryGreen,
                          onRefresh: _handleRefresh,
                          child: CustomScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            slivers: [
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(10, 10, 10, 6),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // Compact White Category Header
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(11),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: LutonColors.hairline,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 34,
                                              height: 34,
                                              decoration: BoxDecoration(
                                                color: LutonColors
                                                    .primaryGreenTint,
                                                borderRadius:
                                                    BorderRadius.circular(9),
                                              ),
                                              child: Icon(
                                                _iconForCategory(
                                                    _selectedCategory),
                                                color: LutonColors
                                                    .primaryGreenDark,
                                                size: 18,
                                              ),
                                            ),
                                            const SizedBox(width: 9),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    _selectedCategory == 'All'
                                                        ? 'All Pharmacy Categories'
                                                        : _selectedCategory,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      color: LutonColors
                                                          .inkPrimary,
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                  Text(
                                                    _loadingCategory
                                                        ? 'Loading live stock...'
                                                        : '${products.length} in-stock product(s)',
                                                    style: const TextStyle(
                                                      color: LutonColors
                                                          .primaryGreenDark,
                                                      fontSize: 10.8,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 8),

                                      // OTC / Rx Filter + Sort Bar
                                      Row(
                                        children: [
                                          Expanded(
                                            child: SingleChildScrollView(
                                              scrollDirection: Axis.horizontal,
                                              child: Row(
                                                children: [
                                                  _RxFilterPill(
                                                    label: 'All',
                                                    selected: _rxFilter ==
                                                        _RxFilterMode.all,
                                                    onTap: () => setState(() =>
                                                        _rxFilter =
                                                            _RxFilterMode.all),
                                                  ),
                                                  const SizedBox(width: 5),
                                                  _RxFilterPill(
                                                    label: 'OTC',
                                                    selected: _rxFilter ==
                                                        _RxFilterMode.otcOnly,
                                                    onTap: () => setState(() =>
                                                        _rxFilter =
                                                            _RxFilterMode
                                                                .otcOnly),
                                                  ),
                                                  const SizedBox(width: 5),
                                                  _RxFilterPill(
                                                    label: 'Rx',
                                                    selected: _rxFilter ==
                                                        _RxFilterMode.rxOnly,
                                                    isRed: true,
                                                    onTap: () => setState(() =>
                                                        _rxFilter =
                                                            _RxFilterMode
                                                                .rxOnly),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          InkWell(
                                            onTap: _openSortSheet,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: LutonColors.hairline,
                                                ),
                                              ),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.sort_rounded,
                                                    size: 14,
                                                    color:
                                                        LutonColors.inkPrimary,
                                                  ),
                                                  SizedBox(width: 3),
                                                  Text(
                                                    'Sort',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              if (_loadingCategory)
                                const SliverToBoxAdapter(
                                  child: Padding(
                                    padding: EdgeInsets.all(32),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        color: LutonColors.primaryGreen,
                                      ),
                                    ),
                                  ),
                                )
                              else if (products.isEmpty)
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Container(
                                      padding: const EdgeInsets.all(18),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: LutonColors.hairline,
                                        ),
                                      ),
                                      child: Column(
                                        children: [
                                          const Icon(
                                            Icons.inventory_2_outlined,
                                            size: 32,
                                            color: LutonColors.inkMuted,
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            'No in-stock items in $_selectedCategory right now',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: LutonColors.inkPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          const Text(
                                            'Browse all live in-stock medicines or search for a specific item or alternative.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: LutonColors.inkSecondary,
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          FilledButton(
                                            onPressed: () => setState(() {
                                              _selectedCategory = 'All';
                                              _rxFilter = _RxFilterMode.all;
                                            }),
                                            child: const Text(
                                              'Show All In-Stock',
                                              style: TextStyle(fontSize: 12),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                )
                              else
                                SliverPadding(
                                  padding:
                                      const EdgeInsets.fromLTRB(10, 4, 10, 24),
                                  sliver: SliverGrid(
                                    delegate: SliverChildBuilderDelegate(
                                      (context, index) {
                                        final product = products[index];
                                        return ProductCard(
                                          product: product,
                                          quantityInCart:
                                              quantitiesById[product.id] ?? 0,
                                          onTap: () => context
                                              .push('/product/${product.id}'),
                                          onAdd: () =>
                                              _handleAddToCart(product),
                                        );
                                      },
                                      childCount: products.length,
                                    ),
                                    gridDelegate:
                                        const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      mainAxisSpacing: 8,
                                      crossAxisSpacing: 8,
                                      childAspectRatio: 0.56,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildBrandsGrid(List<({String id, String name, int count})> brands) {
    if (brands.isEmpty) {
      return const Center(
        child: Text(
          'No brands loaded yet. Pull to refresh on Home.',
          style: TextStyle(color: LutonColors.inkSecondary),
        ),
      );
    }

    return RefreshIndicator(
      color: LutonColors.primaryGreen,
      onRefresh: _handleRefresh,
      child: GridView.builder(
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.2,
        ),
        itemCount: brands.length,
        itemBuilder: (context, index) {
          final b = brands[index];
          return Material(
            color: Colors.white,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: LutonColors.hairline),
            ),
            child: InkWell(
              onTap: () {
                if (b.id.isNotEmpty) {
                  context.push(
                    '/shop?brandId=${Uri.encodeQueryComponent(b.id)}&brandName=${Uri.encodeQueryComponent(b.name)}',
                  );
                } else {
                  context.push('/shop?q=${Uri.encodeQueryComponent(b.name)}');
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: LutonColors.primaryGreenTint,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        b.name.substring(0, 1).toUpperCase(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          color: LutonColors.primaryGreenDark,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.8,
                              fontWeight: FontWeight.w800,
                              color: LutonColors.inkPrimary,
                            ),
                          ),
                          Text(
                            '${b.count} product(s)',
                            style: const TextStyle(
                              fontSize: 10.8,
                              color: LutonColors.inkMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 17,
                      color: LutonColors.inkMuted,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  static IconData _iconForCategory(String name) {
    final lower = name.toLowerCase();
    if (lower == 'all') return Icons.apps_rounded;
    if (lower.contains('pain') || lower.contains('analg') || lower.contains('antiinflam')) {
      return Icons.healing_rounded;
    }
    if (lower.contains('cvs') || lower.contains('cardio') || lower.contains('heart')) {
      return Icons.favorite_outline_rounded;
    }
    if (lower.contains('gut') || lower.contains('stomach') || lower.contains('gastro')) {
      return Icons.spa_outlined;
    }
    if (lower.contains('device') || lower.contains('monitor')) {
      return Icons.monitor_heart_outlined;
    }
    if (lower.contains('allergy') || lower.contains('antihist')) {
      return Icons.air_rounded;
    }
    if (lower.contains('vitamin') || lower.contains('supplement')) {
      return Icons.wb_sunny_outlined;
    }
    if (lower.contains('baby') || lower.contains('mother')) {
      return Icons.child_care_rounded;
    }
    if (lower.contains('skin') || lower.contains('topical') || lower.contains('personal')) {
      return Icons.clean_hands_outlined;
    }
    return Icons.medication_outlined;
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected
                  ? LutonColors.primaryGreenDark
                  : LutonColors.inkSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.2,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected
                    ? LutonColors.primaryGreenDark
                    : LutonColors.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RxFilterPill extends StatelessWidget {
  const _RxFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.isRed = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool isRed;

  @override
  Widget build(BuildContext context) {
    final activeBg =
        isRed ? LutonColors.accentRed : LutonColors.primaryGreen;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? activeBg : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? activeBg : LutonColors.hairline,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : LutonColors.inkSecondary,
          ),
        ),
      ),
    );
  }
}
