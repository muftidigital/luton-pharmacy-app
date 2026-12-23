import 'package:dio/dio.dart';

import '../core/api_config.dart';
import '../models/brand.dart';
import '../models/category.dart';
import '../models/product.dart';
import '../services/api_client.dart';
import '../services/mock_catalog_service.dart';

class CatalogResult<T> {
  const CatalogResult({
    required this.data,
    required this.isFromApi,
  });

  final T data;
  final bool isFromApi;
}

class CatalogRepository {
  CatalogRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<CatalogResult<List<Category>>> fetchCategories() async {
    try {
      final response = await _api.get(ApiConfig.categories);
      final unwrapped = ApiClient.unwrapData(response.data);
      final rawList = _extractList(unwrapped, fallbackKeys: const ['categories']);
      if (rawList != null && rawList.isNotEmpty) {
        final parsed = rawList
            .whereType<Map<String, dynamic>>()
            .map(Category.fromJson)
            .where((c) => c.showInStorefront && c.name.trim().isNotEmpty)
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

        if (parsed.isNotEmpty) {
          return CatalogResult(data: parsed, isFromApi: true);
        }
      }
    } on DioException {
      // Fall back cleanly to offline catalog.
    } catch (_) {
      // Fall back cleanly to offline catalog.
    }

    if (!ApiClient.allowOfflineFallbacks) {
      return const CatalogResult(data: [], isFromApi: false);
    }
    return CatalogResult(data: fallbackCategories(), isFromApi: false);
  }

  Future<CatalogResult<List<Brand>>> fetchBrands() async {
    try {
      final response = await _api.get(ApiConfig.brands);
      final unwrapped = ApiClient.unwrapData(response.data);
      final rawList = _extractList(unwrapped, fallbackKeys: const ['brands']);
      if (rawList != null && rawList.isNotEmpty) {
        final parsed = rawList
            .whereType<Map<String, dynamic>>()
            .map(Brand.fromJson)
            .where((b) => b.name.trim().isNotEmpty)
            .toList();

        if (parsed.isNotEmpty) {
          return CatalogResult(data: parsed, isFromApi: true);
        }
      }
    } on DioException {
      // Fall back cleanly to offline brands.
    } catch (_) {
      // Fall back cleanly to offline brands.
    }

    if (!ApiClient.allowOfflineFallbacks) {
      return const CatalogResult(data: [], isFromApi: false);
    }
    return CatalogResult(data: fallbackBrands(), isFromApi: false);
  }

  /// Fetches products from `GET /products` supporting `category_id`, `brand_id`,
  /// `q`, `requires_prescription`, and `filter=offers|promotions|new|fast_selling`.
  /// Strictly filters out any item with `stock_quantity <= 0`.
  Future<CatalogResult<List<Product>>> fetchProducts({
    String? q,
    String? search,
    String? category,
    String? categoryId,
    String? brandId,
    String? brandName,
    bool? requiresPrescription,
    String? filter,
  }) async {
    final effectiveQuery = (q ?? search ?? '').trim();

    try {
      final query = <String, dynamic>{
        'per_page': 100,
      };
      if (effectiveQuery.isNotEmpty) {
        query['q'] = effectiveQuery;
        query['search'] = effectiveQuery;
      }
      if (categoryId != null && categoryId.trim().isNotEmpty) {
        query['category_id'] = categoryId.trim();
      } else if (category != null &&
          category.isNotEmpty &&
          category != 'All' &&
          category != 'Rx Essentials') {
        query['category'] = category;
      }
      if (brandId != null && brandId.trim().isNotEmpty) {
        query['brand_id'] = brandId.trim();
      }
      if (requiresPrescription != null) {
        query['requires_prescription'] = requiresPrescription ? 1 : 0;
      } else if (category == 'Rx Essentials') {
        query['requires_prescription'] = 1;
      }
      if (filter != null &&
          filter.trim().isNotEmpty &&
          filter != 'all' &&
          filter != 'otc' &&
          filter != 'rx') {
        query['filter'] = filter.trim();
      }

      final response = await _api.get(
        ApiConfig.products,
        queryParameters: query.isEmpty ? null : query,
      );
      final unwrapped = ApiClient.unwrapData(response.data);
      final rawList = _extractList(unwrapped, fallbackKeys: const ['products']);
      if (rawList != null) {
        final parsed = rawList
            .whereType<Map<String, dynamic>>()
            .map(Product.fromJson)
            .where((p) => p.name.trim().isNotEmpty && p.stockQty > 0)
            .toList();
        return CatalogResult(data: parsed, isFromApi: true);
      }
    } on DioException {
      // Fall back cleanly to offline catalog.
    } catch (_) {
      // Fall back cleanly to offline catalog.
    }

    if (!ApiClient.allowOfflineFallbacks) {
      return const CatalogResult(data: [], isFromApi: false);
    }

    return CatalogResult(
      data: _filterFallbackProducts(
        q: effectiveQuery,
        category: category,
        categoryId: categoryId,
        brandId: brandId,
        brandName: brandName,
        requiresPrescription: requiresPrescription,
        filter: filter,
      ),
      isFromApi: false,
    );
  }

  static List<Category> fallbackCategories() {
    var order = 1;
    return MockCatalogService.categories
        .where((name) => name != 'All')
        .map(
          (name) => Category(
            id: 'cat-$order',
            name: name,
            slug: name.toLowerCase().replaceAll(' ', '-'),
            sortOrder: order++,
            showInStorefront: true,
          ),
        )
        .toList();
  }

  static List<Brand> fallbackBrands() {
    final counts = <String, int>{};
    for (final p in MockCatalogService.products.where((p) => p.stockQty > 0)) {
      counts[p.brand] = (counts[p.brand] ?? 0) + 1;
    }
    var idx = 1;
    return counts.entries.map((entry) {
      final slug =
          entry.key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
      return Brand(
        id: 'brand-${idx++}',
        name: entry.key,
        slug: slug,
        productCount: entry.value,
      );
    }).toList();
  }

  static List<Product> _filterFallbackProducts({
    String? q,
    String? category,
    String? categoryId,
    String? brandId,
    String? brandName,
    bool? requiresPrescription,
    String? filter,
  }) {
    var items = MockCatalogService.products.where((p) => p.stockQty > 0).toList();

    if (category != null && category.isNotEmpty && category != 'All') {
      if (category == 'Rx Essentials') {
        items = items
            .where((p) => p.requiresPrescription || p.category == 'Rx Essentials')
            .toList();
      } else {
        items = items
            .where((p) => p.category.toLowerCase() == category.toLowerCase())
            .toList();
      }
    } else if (categoryId != null && categoryId.isNotEmpty) {
      final matchedCat = fallbackCategories()
          .where((c) => c.id == categoryId)
          .map((c) => c.name)
          .firstOrNull;
      if (matchedCat != null) {
        items = items
            .where((p) =>
                p.categoryId == categoryId ||
                p.category.toLowerCase() == matchedCat.toLowerCase())
            .toList();
      }
    }

    if (brandName != null && brandName.isNotEmpty) {
      items = items
          .where((p) => p.brand.toLowerCase() == brandName.toLowerCase())
          .toList();
    } else if (brandId != null && brandId.isNotEmpty) {
      final matchedBrand = fallbackBrands()
          .where((b) => b.id == brandId)
          .map((b) => b.name)
          .firstOrNull;
      if (matchedBrand != null) {
        items = items
            .where((p) =>
                p.brandId == brandId ||
                p.brand.toLowerCase() == matchedBrand.toLowerCase())
            .toList();
      }
    }

    if (requiresPrescription != null) {
      items = items
          .where((p) => p.requiresPrescription == requiresPrescription)
          .toList();
    }

    switch (filter) {
      case 'offers':
        items = items.where((p) => p.hasDiscount).toList();
      case 'promotions':
        items = items
            .where((p) => p.isPromotion || p.discountPercent >= 15)
            .toList();
      case 'new':
        items = items.where((p) => p.isNewArrival).toList();
      case 'fast_selling':
        items = items
            .where((p) => p.isFastSelling || p.reviewCount >= 100)
            .toList();
      case 'otc':
        items = items.where((p) => !p.requiresPrescription).toList();
      case 'rx':
        items = items.where((p) => p.requiresPrescription).toList();
    }

    final query = (q ?? '').trim().toLowerCase();
    if (query.isNotEmpty) {
      items = items.where((p) {
        return p.name.toLowerCase().contains(query) ||
            p.brand.toLowerCase().contains(query) ||
            p.category.toLowerCase().contains(query) ||
            p.sku.toLowerCase().contains(query);
      }).toList();
    }
    return items;
  }

  static List<dynamic>? _extractList(
    dynamic payload, {
    List<String> fallbackKeys = const [],
  }) {
    if (payload is List<dynamic>) return payload;
    if (payload is Map<String, dynamic>) {
      if (payload['data'] is List<dynamic>) {
        return payload['data'] as List<dynamic>;
      }
      for (final key in fallbackKeys) {
        if (payload[key] is List<dynamic>) {
          return payload[key] as List<dynamic>;
        }
      }
    }
    return null;
  }
}
