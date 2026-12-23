import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme.dart';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../widgets/product_card.dart';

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
  String _selectedDepartment = 'All';
  String? _selectedSubCategory;
  _RxFilterMode _rxFilter = _RxFilterMode.all;
  _SortOption _sortOption = _SortOption.popular;

  List<Product> _filterProducts(CatalogState catalog) {
    var items = catalog.productsForDepartment(_selectedDepartment);

    if (_rxFilter == _RxFilterMode.otcOnly) {
      items = items.where((p) => !p.requiresPrescription).toList();
    } else if (_rxFilter == _RxFilterMode.rxOnly) {
      items = items.where((p) => p.requiresPrescription).toList();
    }

    if (_selectedSubCategory == 'Flash Deals') {
      items = items.where((p) => p.hasDiscount).toList();
    } else if (_selectedSubCategory == 'Best Sellers') {
      items = items.where((p) => p.reviewCount >= 100).toList();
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

  Future<void> _handleRefresh() {
    final rxBool = switch (_rxFilter) {
      _RxFilterMode.all => null,
      _RxFilterMode.otcOnly => false,
      _RxFilterMode.rxOnly => true,
    };
    return ref.read(catalogProvider.notifier).refresh(
          category: _selectedDepartment,
          requiresPrescription: rxBool,
        );
  }

  void _openSortSheet() {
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
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: LutonColors.border,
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
                    color: LutonColors.textPrimary,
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
                          : LutonColors.textMuted,
                    ),
                    title: Text(
                      option.label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected
                            ? LutonColors.primaryDarkGreen
                            : LutonColors.textPrimary,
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

  @override
  Widget build(BuildContext context) {
    final cartItems = ref.watch(cartProvider);
    final cartCount = ref.watch(cartCountProvider);
    final catalog = ref.watch(catalogProvider);
    final departments = catalog.departmentNames;
    if (!departments.contains(_selectedDepartment)) {
      _selectedDepartment = 'All';
    }
    final quantitiesById = <String, int>{
      for (final item in cartItems) item.product.id: item.quantity,
    };

    final activeCategoryObj = catalog.categories
        .where((c) => c.name == _selectedDepartment)
        .firstOrNull;
    final bannerTitle = _selectedDepartment == 'All'
        ? 'All Pharmacy Departments'
        : _selectedDepartment;
    final bannerSubtitle = activeCategoryObj != null &&
            activeCategoryObj.description.isNotEmpty
        ? activeCategoryObj.description
        : 'Live genuine stock from Luton Hospital Pharmacy';
    const subCategories = ['All Items', 'Best Sellers', 'Flash Deals'];
    final products = _filterProducts(catalog);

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
              'Departments',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkPrimary,
              ),
            ),
            Text(
              '${catalog.inStockProducts.length} genuine items • Luton Pharmacy',
              style: const TextStyle(
                fontSize: 11,
                color: LutonColors.inkMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => context.push('/shop'),
            style: TextButton.styleFrom(
              foregroundColor: LutonColors.primaryGreen,
            ),
            icon: const Icon(Icons.storefront_rounded, size: 17),
            label: const Text(
              'Shop All',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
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
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Left Vertical Department Rail.
          Container(
            width: 88,
            decoration: const BoxDecoration(
              color: LutonColors.surface,
              border: Border(
                right: BorderSide(color: LutonColors.border),
              ),
            ),
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 6),
              itemCount: departments.length,
              itemBuilder: (context, index) {
                final dept = departments[index];
                final selected = dept == _selectedDepartment;
                return InkWell(
                  onTap: () {
                    setState(() {
                      _selectedDepartment = dept;
                      _selectedSubCategory = null;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? LutonColors.primarySoftGreen
                          : Colors.transparent,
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
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: selected
                                ? LutonColors.primaryGreen
                                : LutonColors.background,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            _iconForDepartment(dept),
                            size: 18,
                            color: selected
                                ? Colors.white
                                : LutonColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          dept,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            height: 1.15,
                            fontWeight:
                                selected ? FontWeight.w800 : FontWeight.w500,
                            color: selected
                                ? LutonColors.primaryDarkGreen
                                : LutonColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Right Detail Panel.
          Expanded(
            child: RefreshIndicator(
              color: LutonColors.primaryGreen,
              onRefresh: _handleRefresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                // Clean Airy Clinical Department Header Card (no heavy green wall).
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
                    child: Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: LutonColors.cardWhite,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: LutonColors.hairline),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: LutonColors.primaryGreenTint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              _iconForDepartment(_selectedDepartment),
                              color: LutonColors.primaryGreen,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        bannerTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: LutonColors.inkPrimary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: LutonColors.canvasGray,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        '${products.length} items',
                                        style: const TextStyle(
                                          color: LutonColors.inkSecondary,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  bannerSubtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: LutonColors.inkMuted,
                                    fontSize: 11,
                                    height: 1.25,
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

                // Sub-category Chips.
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      itemCount: subCategories.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (context, index) {
                        final sub = subCategories[index];
                        final active = _selectedSubCategory == sub;
                        return ChoiceChip(
                          label: Text(sub),
                          selected: active,
                          showCheckmark: false,
                          onSelected: (_) {
                            setState(() {
                              _selectedSubCategory = active ? null : sub;
                            });
                          },
                          visualDensity: VisualDensity.compact,
                          labelStyle: TextStyle(
                            fontSize: 11,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
                            color: active
                                ? Colors.white
                                : LutonColors.textPrimary,
                          ),
                        );
                      },
                    ),
                  ),
                ),

                // OTC / Rx Filter Toggle + Sort Sheet Button.
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _MiniFilterPill(
                                  label: 'All',
                                  selected: _rxFilter == _RxFilterMode.all,
                                  onTap: () => setState(
                                    () => _rxFilter = _RxFilterMode.all,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                _MiniFilterPill(
                                  label: 'OTC',
                                  selected: _rxFilter == _RxFilterMode.otcOnly,
                                  onTap: () => setState(
                                    () => _rxFilter = _RxFilterMode.otcOnly,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                _MiniFilterPill(
                                  label: 'Rx',
                                  isAccentRed: true,
                                  selected: _rxFilter == _RxFilterMode.rxOnly,
                                  onTap: () => setState(
                                    () => _rxFilter = _RxFilterMode.rxOnly,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: _openSortSheet,
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: LutonColors.surface,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: LutonColors.border),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.sort_rounded,
                                  size: 15,
                                  color: LutonColors.textPrimary,
                                ),
                                SizedBox(width: 3),
                                Text(
                                  'Sort',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: LutonColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Dense 2-Column Product Grid.
                if (products.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.medication_liquid_rounded,
                            size: 40,
                            color: LutonColors.textMuted,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'No items match this filter',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: LutonColors.textPrimary,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _rxFilter = _RxFilterMode.all;
                                _selectedSubCategory = null;
                              });
                            },
                            child: const Text('Clear filters'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 20),
                    sliver: SliverGrid(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final product = products[index];
                          return ProductCard(
                            product: product,
                            quantityInCart: quantitiesById[product.id] ?? 0,
                            onTap: () => context.push('/product/${product.id}'),
                            onAdd: () => _handleAddToCart(product),
                          );
                        },
                        childCount: products.length,
                      ),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        mainAxisExtent: ProductCard.uniformHeight,
                      ),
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

  static IconData _iconForDepartment(String dept) {
    return switch (dept) {
      'All' => Icons.apps_rounded,
      'Pain Relief' => Icons.healing_rounded,
      'Allergy' => Icons.air_rounded,
      'Antibiotics' => Icons.vaccines_rounded,
      'Vitamins' => Icons.wb_sunny_rounded,
      'Baby Care' => Icons.child_care_rounded,
      'Devices' => Icons.monitor_heart_rounded,
      'Rx Essentials' => Icons.medication_rounded,
      _ => Icons.local_pharmacy_rounded,
    };
  }
}

class _MiniFilterPill extends StatelessWidget {
  const _MiniFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.isAccentRed = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool isAccentRed;

  @override
  Widget build(BuildContext context) {
    final activeBg =
        isAccentRed ? LutonColors.accentRed : LutonColors.primaryGreen;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? activeBg : LutonColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? activeBg : LutonColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : LutonColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
