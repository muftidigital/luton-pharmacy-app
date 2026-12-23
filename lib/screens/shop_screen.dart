import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme.dart';
import '../models/brand.dart';
import '../models/category.dart';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../widgets/product_card.dart';

class _ShopFilterChip {
  const _ShopFilterChip({
    required this.key,
    required this.label,
    this.isAccentRed = false,
  });

  final String key;
  final String label;
  final bool isAccentRed;
}

class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({
    super.key,
    this.initialFilter = 'all',
    this.initialCategoryId,
    this.initialCategoryName,
    this.initialBrandId,
    this.initialBrandName,
    this.initialQuery = '',
  });

  final String initialFilter;
  final String? initialCategoryId;
  final String? initialCategoryName;
  final String? initialBrandId;
  final String? initialBrandName;
  final String initialQuery;

  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  late final TextEditingController _searchController;
  late String _activeFilter;
  String? _selectedCategoryId;
  String? _selectedCategoryName;
  String? _selectedBrandId;
  String? _selectedBrandName;
  String _searchQuery = '';
  String _sortBy = 'featured'; // featured, price_low, price_high, newest

  static const List<_ShopFilterChip> _filterChips = [
    _ShopFilterChip(key: 'all', label: 'All'),
    _ShopFilterChip(key: 'offers', label: 'Offers'),
    _ShopFilterChip(key: 'promotions', label: 'Promotions'),
    _ShopFilterChip(key: 'new', label: 'New'),
    _ShopFilterChip(key: 'fast_selling', label: 'Fast Selling'),
    _ShopFilterChip(key: 'otc', label: 'OTC Only'),
    _ShopFilterChip(key: 'rx', label: 'Rx Only', isAccentRed: true),
  ];

  @override
  void initState() {
    super.initState();
    _activeFilter = widget.initialFilter.isEmpty ? 'all' : widget.initialFilter;
    _selectedCategoryId = widget.initialCategoryId;
    _selectedCategoryName = widget.initialCategoryName;
    _selectedBrandId = widget.initialBrandId;
    _selectedBrandName = widget.initialBrandName;
    _searchQuery = widget.initialQuery;
    _searchController = TextEditingController(text: _searchQuery);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final catalog = ref.read(catalogProvider);
      if (catalog.lastSyncedAt == null && !catalog.isLoading) {
        _refreshFromApi();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshFromApi() {
    final rxFlag = _activeFilter == 'rx'
        ? true
        : (_activeFilter == 'otc' ? false : null);
    return ref.read(catalogProvider.notifier).refresh(
          q: _searchQuery,
          categoryId: _selectedCategoryId,
          category: _selectedCategoryName,
          brandId: _selectedBrandId,
          requiresPrescription: rxFlag,
          filter: _activeFilter,
        );
  }

  void _openCategoryFilterSheet(List<Category> categories) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: LutonColors.surface,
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
                Row(
                  children: [
                    const Text(
                      'Filter by Category',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    if (_selectedCategoryId != null ||
                        _selectedCategoryName != null)
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _selectedCategoryId = null;
                            _selectedCategoryName = null;
                          });
                          Navigator.of(sheetContext).pop();
                        },
                        child: const Text('Clear'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          _selectedCategoryId == null &&
                                  _selectedCategoryName == null
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          color: LutonColors.primaryGreen,
                        ),
                        title: const Text(
                          'All Categories',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        onTap: () {
                          setState(() {
                            _selectedCategoryId = null;
                            _selectedCategoryName = null;
                          });
                          Navigator.of(sheetContext).pop();
                        },
                      ),
                      ...categories.map((cat) {
                        final selected = _selectedCategoryId == cat.id ||
                            _selectedCategoryName == cat.name;
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            selected
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            color: selected
                                ? LutonColors.primaryGreen
                                : LutonColors.textMuted,
                          ),
                          title: Text(
                            cat.name,
                            style: TextStyle(
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                          onTap: () {
                            setState(() {
                              _selectedCategoryId = cat.id;
                              _selectedCategoryName = cat.name;
                            });
                            Navigator.of(sheetContext).pop();
                          },
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openBrandFilterSheet(List<Brand> brands) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: LutonColors.surface,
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
                Row(
                  children: [
                    const Text(
                      'Filter by Brand',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    if (_selectedBrandId != null || _selectedBrandName != null)
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _selectedBrandId = null;
                            _selectedBrandName = null;
                          });
                          Navigator.of(sheetContext).pop();
                        },
                        child: const Text('Clear'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          _selectedBrandId == null && _selectedBrandName == null
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          color: LutonColors.primaryGreen,
                        ),
                        title: const Text(
                          'All Brands',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        onTap: () {
                          setState(() {
                            _selectedBrandId = null;
                            _selectedBrandName = null;
                          });
                          Navigator.of(sheetContext).pop();
                        },
                      ),
                      ...brands.map((brand) {
                        final selected = _selectedBrandId == brand.id ||
                            _selectedBrandName == brand.name;
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            selected
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            color: selected
                                ? LutonColors.primaryGreen
                                : LutonColors.textMuted,
                          ),
                          title: Text(
                            brand.name,
                            style: TextStyle(
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                          trailing: brand.productCount > 0
                              ? Text(
                                  '${brand.productCount}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: LutonColors.textMuted,
                                  ),
                                )
                              : null,
                          onTap: () {
                            setState(() {
                              _selectedBrandId = brand.id;
                              _selectedBrandName = brand.name;
                            });
                            Navigator.of(sheetContext).pop();
                          },
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openSortSheet() {
    const options = [
      ('featured', 'Featured'),
      ('price_low', 'Price: Low to High'),
      ('price_high', 'Price: High to Low'),
      ('newest', 'Newest'),
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: LutonColors.cardWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sort Medicines',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              ...options.map((entry) {
                final selected = _sortBy == entry.$1;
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
                    entry.$2,
                    style: TextStyle(
                      fontWeight:
                          selected ? FontWeight.w800 : FontWeight.w500,
                    ),
                  ),
                  onTap: () {
                    setState(() => _sortBy = entry.$1);
                    Navigator.of(sheetContext).pop();
                  },
                );
              }),
            ],
          ),
        ),
      ),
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
            label: 'View Cart',
            textColor: const Color(0xFF86EFAC),
            onPressed: () => context.push('/cart'),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final cartItems = ref.watch(cartProvider);
    final cartCount = ref.watch(cartCountProvider);

    final quantitiesById = <String, int>{
      for (final item in cartItems) item.product.id: item.quantity,
    };

    final rawProducts = catalog.filterProducts(
      query: _searchQuery,
      categoryId: _selectedCategoryId,
      categoryName: _selectedCategoryName,
      brandId: _selectedBrandId,
      brandName: _selectedBrandName,
      filter: _activeFilter,
    );
    final products = List<Product>.from(rawProducts);
    switch (_sortBy) {
      case 'price_low':
        products.sort((a, b) => a.effectivePrice.compareTo(b.effectivePrice));
      case 'price_high':
        products.sort((a, b) => b.effectivePrice.compareTo(a.effectivePrice));
      case 'newest':
        products.sort((a, b) =>
            (b.isNewArrival ? 1 : 0).compareTo(a.isNewArrival ? 1 : 0));
      default:
        break;
    }

    final hasFacetFilter = _selectedCategoryId != null ||
        _selectedCategoryName != null ||
        _selectedBrandId != null ||
        _selectedBrandName != null ||
        _activeFilter != 'all' ||
        _searchQuery.isNotEmpty;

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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Shop All',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkPrimary,
              ),
            ),
            Text(
              '${products.length} genuine in-stock items • Luton Pharmacy',
              style: const TextStyle(
                fontSize: 11,
                color: LutonColors.inkMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => context.push('/cart'),
            tooltip: 'Open Cart',
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: LutonColors.primaryGreenTint,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(
                    Icons.shopping_cart_outlined,
                    size: 19,
                    color: LutonColors.primaryGreenDark,
                  ),
                ),
                if (cartCount > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      constraints: const BoxConstraints(minWidth: 17),
                      decoration: BoxDecoration(
                        color: LutonColors.accentRed,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white, width: 1.3),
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
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Sticky Search Bar.
          Container(
            color: LutonColors.primaryGreen,
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
            child: Container(
              height: 42,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 10),
                  const Icon(
                    Icons.search_rounded,
                    color: LutonColors.textMuted,
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) =>
                          setState(() => _searchQuery = value),
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _refreshFromApi(),
                      style: const TextStyle(fontSize: 13.5),
                      decoration: const InputDecoration(
                        hintText: 'Search medicines, brands, SKU...',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  if (_searchQuery.isNotEmpty)
                    IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: const Icon(Icons.close_rounded, size: 18),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ),
          ),

          // Horizontal Filter Chips (All, Offers, Promotions, New, Fast Selling, OTC Only, Rx Only).
          Container(
            color: LutonColors.surface,
            padding: const EdgeInsets.only(top: 8, bottom: 8),
            child: Column(
              children: [
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: _filterChips.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (context, index) {
                      final chip = _filterChips[index];
                      final selected = _activeFilter == chip.key;
                      final selectedBg = chip.isAccentRed
                          ? LutonColors.accentRed
                          : LutonColors.primaryGreen;
                      return ChoiceChip(
                        label: Text(chip.label),
                        selected: selected,
                        showCheckmark: false,
                        onSelected: (_) =>
                            setState(() => _activeFilter = chip.key),
                        selectedColor: selectedBg,
                        backgroundColor: LutonColors.background,
                        side: BorderSide(
                          color: selected ? selectedBg : LutonColors.border,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected
                              ? Colors.white
                              : LutonColors.textPrimary,
                        ),
                        visualDensity: VisualDensity.compact,
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                // Database Category & Brand filter buttons.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: _FacetTriggerButton(
                          icon: Icons.category_outlined,
                          label: _selectedCategoryName ?? 'All Categories',
                          active: _selectedCategoryId != null ||
                              _selectedCategoryName != null,
                          onTap: () =>
                              _openCategoryFilterSheet(catalog.categories),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _FacetTriggerButton(
                          icon: Icons.verified_outlined,
                          label: _selectedBrandName ?? 'All Brands',
                          active: _selectedBrandId != null ||
                              _selectedBrandName != null,
                          onTap: () => _openBrandFilterSheet(catalog.brands),
                        ),
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: () => _openSortSheet(),
                        borderRadius: BorderRadius.circular(9),
                        child: Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 9),
                          decoration: BoxDecoration(
                            color: _sortBy != 'featured'
                                ? LutonColors.primaryGreenTint
                                : LutonColors.canvasGray,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: _sortBy != 'featured'
                                  ? LutonColors.primaryGreen
                                  : LutonColors.hairline,
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.sort_rounded, size: 16),
                              SizedBox(width: 3),
                              Text(
                                'Sort',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (hasFacetFilter) ...[
                        const SizedBox(width: 6),
                        IconButton(
                          tooltip: 'Reset all filters',
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _searchQuery = '';
                              _activeFilter = 'all';
                              _selectedCategoryId = null;
                              _selectedCategoryName = null;
                              _selectedBrandId = null;
                              _selectedBrandName = null;
                            });
                          },
                          icon: const Icon(
                            Icons.refresh_rounded,
                            size: 20,
                            color: LutonColors.accentRed,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Product Grid with Pull-to-Refresh.
          Expanded(
            child: RefreshIndicator(
              color: LutonColors.primaryGreen,
              onRefresh: _refreshFromApi,
              child: products.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 64,
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.inventory_2_outlined,
                                size: 46,
                                color: LutonColors.textMuted,
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'No in-stock medicines match your filters',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: LutonColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {
                                    _searchQuery = '';
                                    _activeFilter = 'all';
                                    _selectedCategoryId = null;
                                    _selectedCategoryName = null;
                                    _selectedBrandId = null;
                                    _selectedBrandName = null;
                                  });
                                },
                                child: const Text('Clear all filters'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                            child: Row(
                              children: [
                                Text(
                                  '${products.length} in-stock item(s)',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: LutonColors.textSecondary,
                                  ),
                                ),
                                const Spacer(),
                                if (catalog.isLoading)
                                  const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: LutonColors.primaryGreen,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                          sliver: SliverLayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.crossAxisExtent;
                              final columns = width >= 960
                                  ? 4
                                  : (width >= 620 ? 3 : 2);
                              return SliverGrid(
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) {
                                    final product = products[index];
                                    return ProductCard(
                                      product: product,
                                      quantityInCart:
                                          quantitiesById[product.id] ?? 0,
                                      onTap: () =>
                                          context.push('/product/${product.id}'),
                                      onAdd: () => _handleAddToCart(product),
                                    );
                                  },
                                  childCount: products.length,
                                ),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  mainAxisSpacing: 10,
                                  crossAxisSpacing: 10,
                                  mainAxisExtent: ProductCard.uniformHeight,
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
    );
  }
}

class _FacetTriggerButton extends StatelessWidget {
  const _FacetTriggerButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active ? LutonColors.primarySoftGreen : LutonColors.background,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: active ? LutonColors.primaryGreen : LutonColors.border,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: active
                  ? LutonColors.primaryDarkGreen
                  : LutonColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                  color: active
                      ? LutonColors.primaryDarkGreen
                      : LutonColors.textPrimary,
                ),
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: LutonColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
