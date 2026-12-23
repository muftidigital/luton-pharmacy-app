import 'dart:math' as math;

import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/brand.dart';
import '../models/category.dart';
import '../models/product.dart';
import '../repositories/catalog_repository.dart';
import '../services/api_client.dart';
import '../services/mock_catalog_service.dart';
import 'auth_provider.dart';

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return CatalogRepository(apiClient: apiClient);
});

@immutable
class CatalogState {
  const CatalogState({
    required this.categories,
    required this.brands,
    required this.products,
    this.isLoading = false,
    this.isFromApi = false,
    this.lastSyncedAt,
    this.displaySeed = 0,
  });

  final List<Category> categories;
  final List<Brand> brands;
  final List<Product> products;
  final bool isLoading;
  final bool isFromApi;
  final DateTime? lastSyncedAt;
  final int displaySeed;

  /// Returns a seed-shuffled copy of [items] whenever [displaySeed] != 0 so
  /// every app launch and pull-to-refresh surfaces fresh products while
  /// keeping card positions stable during scrolling and cart updates.
  List<T> dynamicOrder<T>(List<T> items, {int salt = 0}) {
    final copy = List<T>.from(items);
    if (displaySeed == 0 || copy.length <= 1) return copy;
    copy.shuffle(math.Random(displaySeed ^ salt));
    return copy;
  }

  /// Only in-stock products (`stock_quantity > 0`) are exposed to storefront views.
  List<Product> get inStockProducts =>
      products.where((p) => p.stockQty > 0).toList();

  /// Ordered department display names pulled strictly from live API categories.
  List<String> get departmentNames {
    final names = <String>['All'];
    for (final cat in categories) {
      if (cat.name.trim().isNotEmpty && !names.contains(cat.name)) {
        names.add(cat.name);
      }
    }
    return names;
  }

  List<Product> get offersAndPromotions {
    final list = inStockProducts
        .where((p) => p.hasDiscount || p.isPromotion)
        .toList()
      ..sort((a, b) => b.discountPercent.compareTo(a.discountPercent));
    return list;
  }

  List<Product> get newArrivals {
    final flagged = inStockProducts.where((p) => p.isNewArrival).toList();
    if (flagged.isNotEmpty) return flagged;
    return inStockProducts.reversed.take(6).toList();
  }

  List<Product> get fastSelling {
    final list = List<Product>.from(inStockProducts)
      ..sort((a, b) {
        final fastCmp = (b.isFastSelling ? 1 : 0).compareTo(a.isFastSelling ? 1 : 0);
        if (fastCmp != 0) return fastCmp;
        return b.reviewCount.compareTo(a.reviewCount);
      });
    return list.take(8).toList();
  }

  Product? findProductById(String id) {
    for (final product in products) {
      if (product.id == id) return product;
    }
    if (ApiClient.allowOfflineFallbacks) {
      return MockCatalogService.findById(id);
    }
    return null;
  }

  List<Product> productsForDepartment(String department) {
    final available = inStockProducts;
    if (department == 'All') return available;
    if (department == 'Rx Essentials') {
      return available
          .where((p) => p.requiresPrescription || p.category == 'Rx Essentials')
          .toList();
    }
    final matchingCategory = categories.where((c) => c.name == department);
    final matchId =
        matchingCategory.isNotEmpty ? matchingCategory.first.id : null;
    return available.where((p) {
      if (p.category.toLowerCase() == department.toLowerCase()) return true;
      if (matchId != null && p.categoryId == matchId) return true;
      return false;
    }).toList();
  }

  List<Product> filterProducts({
    String? query,
    String? categoryId,
    String? categoryName,
    String? brandId,
    String? brandName,
    String filter = 'all',
  }) {
    var list = inStockProducts;

    if (categoryId != null && categoryId.isNotEmpty) {
      final matchedName = categoryName ??
          categories.where((c) => c.id == categoryId).map((c) => c.name).firstOrNull;
      if (matchedName == 'Rx Essentials') {
        list = list.where((p) => p.requiresPrescription).toList();
      } else {
        list = list.where((p) {
          if (p.categoryId == categoryId) return true;
          if (matchedName != null &&
              p.category.toLowerCase() == matchedName.toLowerCase()) {
            return true;
          }
          return false;
        }).toList();
      }
    } else if (categoryName != null &&
        categoryName.isNotEmpty &&
        categoryName != 'All') {
      list = productsForDepartment(categoryName);
    }

    if (brandId != null && brandId.isNotEmpty) {
      final matchedBrand = brandName ??
          brands.where((b) => b.id == brandId).map((b) => b.name).firstOrNull;
      list = list.where((p) {
        if (p.brandId == brandId) return true;
        if (matchedBrand != null &&
            p.brand.toLowerCase() == matchedBrand.toLowerCase()) {
          return true;
        }
        return false;
      }).toList();
    } else if (brandName != null && brandName.isNotEmpty) {
      list = list
          .where((p) => p.brand.toLowerCase() == brandName.toLowerCase())
          .toList();
    }

    switch (filter) {
      case 'offers':
        list = list.where((p) => p.hasDiscount).toList()
          ..sort((a, b) => b.discountPercent.compareTo(a.discountPercent));
      case 'promotions':
        list = list.where((p) => p.isPromotion || p.discountPercent >= 15).toList();
      case 'new':
        final marked = list.where((p) => p.isNewArrival).toList();
        list = marked.isNotEmpty ? marked : list.reversed.toList();
      case 'fast_selling':
        list = List<Product>.from(list)
          ..sort((a, b) => b.reviewCount.compareTo(a.reviewCount));
      case 'otc':
        list = list.where((p) => !p.requiresPrescription).toList();
      case 'rx':
        list = list.where((p) => p.requiresPrescription).toList();
    }

    final q = (query ?? '').trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((p) {
        return p.name.toLowerCase().contains(q) ||
            p.brand.toLowerCase().contains(q) ||
            p.category.toLowerCase().contains(q) ||
            p.sku.toLowerCase().contains(q);
      }).toList();
    }

    return list;
  }

  CatalogState copyWith({
    List<Category>? categories,
    List<Brand>? brands,
    List<Product>? products,
    bool? isLoading,
    bool? isFromApi,
    DateTime? lastSyncedAt,
    int? displaySeed,
  }) {
    return CatalogState(
      categories: categories ?? this.categories,
      brands: brands ?? this.brands,
      products: products ?? this.products,
      isLoading: isLoading ?? this.isLoading,
      isFromApi: isFromApi ?? this.isFromApi,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      displaySeed: displaySeed ?? this.displaySeed,
    );
  }
}

class CatalogNotifier extends Notifier<CatalogState> {
  @override
  CatalogState build() {
    if (ApiClient.allowOfflineFallbacks) {
      return CatalogState(
        categories: CatalogRepository.fallbackCategories(),
        brands: CatalogRepository.fallbackBrands(),
        products:
            MockCatalogService.products.where((p) => p.stockQty > 0).toList(),
        isLoading: false,
        isFromApi: false,
      );
    }
    return const CatalogState(
      categories: [],
      brands: [],
      products: [],
      isLoading: false,
      isFromApi: false,
    );
  }

  CatalogRepository get _repo => ref.read(catalogRepositoryProvider);

  /// Fetches `/categories`, `/brands`, and `/products` in parallel, keeping
  /// only in-stock products (`stock_quantity > 0`) and falling back cleanly.
  Future<void> refresh({
    String? q,
    String? search,
    String? category,
    String? categoryId,
    String? brandId,
    bool? requiresPrescription,
    String? filter,
  }) async {
    state = state.copyWith(isLoading: true);

    final results = await Future.wait<dynamic>([
      _repo.fetchCategories(),
      _repo.fetchBrands(),
      _repo.fetchProducts(
        q: q ?? search,
        category: category,
        categoryId: categoryId,
        brandId: brandId,
        requiresPrescription: requiresPrescription,
        filter: filter,
      ),
    ]);

    final catResult = results[0] as CatalogResult<List<Category>>;
    final brandResult = results[1] as CatalogResult<List<Brand>>;
    final prodResult = results[2] as CatalogResult<List<Product>>;

    final effectiveCategories =
        catResult.data.isNotEmpty ? catResult.data : state.categories;
    final effectiveBrands =
        brandResult.data.isNotEmpty ? brandResult.data : state.brands;

    final inStockOnly = _hydrateProducts(
      prodResult.data.where((p) => p.stockQty > 0).toList(),
      brands: effectiveBrands,
      categories: effectiveCategories,
    );

    final hasActiveSearch = (q ?? search ?? '').trim().isNotEmpty;

    state = state.copyWith(
      categories: effectiveCategories,
      brands: effectiveBrands,
      products: inStockOnly.isNotEmpty || hasActiveSearch
          ? inStockOnly
          : _hydrateProducts(
              state.products,
              brands: effectiveBrands,
              categories: effectiveCategories,
            ),
      isLoading: false,
      isFromApi:
          catResult.isFromApi || brandResult.isFromApi || prodResult.isFromApi,
      lastSyncedAt: DateTime.now(),
      displaySeed: DateTime.now().microsecondsSinceEpoch,
    );
  }

  /// Resolves numeric or missing `brand_id` / `category_id` values against
  /// the loaded `/api/v1/brands` and `/api/v1/categories` lists so raw numeric
  /// IDs never leak into cards or product detail views.
  static List<Product> _hydrateProducts(
    List<Product> products, {
    required List<Brand> brands,
    required List<Category> categories,
  }) {
    final brandById = <String, String>{
      for (final b in brands)
        if (b.name.trim().isNotEmpty && !Product.isPurelyNumeric(b.name))
          b.id: b.name.trim(),
    };
    final categoryById = <String, String>{
      for (final c in categories)
        if (c.name.trim().isNotEmpty && !Product.isPurelyNumeric(c.name))
          c.id: c.name.trim(),
    };

    return products.map((product) {
      var resolvedBrand = product.brand.trim();
      final needsBrandLookup =
          resolvedBrand.isEmpty ||
          Product.isPurelyNumeric(resolvedBrand) ||
          resolvedBrand == 'Luton Pharmacy';

      if (needsBrandLookup && product.brandId != null) {
        resolvedBrand = brandById[product.brandId!] ?? '';
      }
      if (resolvedBrand.isEmpty || Product.isPurelyNumeric(resolvedBrand)) {
        resolvedBrand = 'Luton Hospital Pharmacy';
      }

      var resolvedCategory = product.category.trim();
      if ((resolvedCategory.isEmpty ||
              resolvedCategory == 'Pharmacy' ||
              Product.isPurelyNumeric(resolvedCategory)) &&
          product.categoryId != null) {
        resolvedCategory = categoryById[product.categoryId!] ?? resolvedCategory;
      }

      if (resolvedBrand == product.brand &&
          resolvedCategory == product.category) {
        return product;
      }

      return product.copyWith(
        brand: resolvedBrand,
        category: resolvedCategory,
      );
    }).toList();
  }
}

final catalogProvider = NotifierProvider<CatalogNotifier, CatalogState>(
  CatalogNotifier.new,
);
