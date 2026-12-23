import 'package:flutter/foundation.dart';

import '../core/formatters.dart';
import '../core/media_url.dart';

typedef ProductDto = Product;

@immutable
class Product {
  const Product({
    required this.id,
    this.categoryId,
    this.brandId,
    required this.name,
    this.slug = '',
    this.sku = '',
    this.barcode = '',
    required this.brand,
    required this.category,
    this.shortDescription = '',
    required this.description,
    required this.price,
    this.discountPrice,
    this.isOnSale = false,
    this.isFeatured = false,
    this.isPromotion = false,
    this.isNewArrival = false,
    this.isFastSelling = false,
    required this.imageUrl,
    this.galleryUrls = const [],
    this.variations = const [],
    required this.requiresPrescription,
    required this.stockQty,
    required this.packSize,
    this.unitOfMeasure = '',
    this.dosage = '',
    required this.rating,
    required this.reviewCount,
  });

  final String id;
  final String? categoryId;
  final String? brandId;
  final String name;
  final String slug;
  final String sku;
  final String barcode;
  final String brand;
  final String category;
  final String shortDescription;
  final String description;
  final double price;
  final double? discountPrice;
  final bool isOnSale;
  final bool isFeatured;
  final bool isPromotion;
  final bool isNewArrival;
  final bool isFastSelling;
  final String imageUrl;
  final List<String> galleryUrls;
  final List<String> variations;
  final bool requiresPrescription;
  final int stockQty;
  final String packSize;
  final String unitOfMeasure;
  final String dosage;
  final double rating;
  final int reviewCount;

  /// Laravel / Section 4 schema aliases.
  double? get salePrice => discountPrice;
  int get stockQuantity => stockQty;
  String get brandName => displayBrand;
  String get categoryName => category;
  bool get isInStock => stockQty > 0;
  bool get inStock => isInStock;
  bool get isLowStock => stockQty > 0 && stockQty <= 5;
  StockStatus get stockStatus => resolveStockStatus(stockQty);

  /// Safe gallery list always containing at least the primary [imageUrl].
  List<String> get effectiveGallery {
    final urls = <String>[
      if (imageUrl.trim().isNotEmpty) imageUrl.trim(),
      ...galleryUrls
          .map((u) => MediaUrlResolver.resolve(u))
          .where((u) => u.isNotEmpty),
    ];
    final seen = <String>{};
    final unique = <String>[];
    for (final u in urls) {
      if (seen.add(u)) unique.add(u);
    }
    return unique.isEmpty ? const [''] : unique;
  }

  /// Pack size / strength variation options for PDP & Variant Picker Sheet.
  List<String> get effectiveVariations {
    if (variations.isNotEmpty) return variations;
    if (displayPackSize.isNotEmpty) return [displayPackSize, '2x $displayPackSize'];
    return const ['Standard Pack', 'Family Pack (2x)'];
  }

  /// Safe display brand that NEVER leaks raw numeric IDs.
  String get displayBrand {
    final cleaned = brand.trim();
    if (cleaned.isEmpty || isPurelyNumeric(cleaned)) {
      return 'Luton Hospital Pharmacy';
    }
    return cleaned;
  }

  /// Safe display pack size that suppresses meaningless bare numeric values like "1".
  String get displayPackSize {
    final cleaned = packSize.trim();
    if (cleaned.isEmpty || isPurelyNumeric(cleaned)) {
      return '';
    }
    return cleaned;
  }

  /// Effective selling price in KES.
  double get effectivePrice {
    if (discountPrice != null && discountPrice! > 0 && discountPrice! < price) {
      return discountPrice!;
    }
    return price;
  }

  /// Whether this item is actively discounted (`sale_price < price`).
  bool get hasDiscount =>
      discountPrice != null && discountPrice! > 0 && discountPrice! < price;

  /// Amount saved in KES per pack.
  double get savingsAmount => hasDiscount ? (price - effectivePrice) : 0.0;

  /// Whole percentage discount (e.g. 20 for 20% off).
  int get discountPercent {
    if (!hasDiscount || price <= 0) return 0;
    return (((price - discountPrice!) / price) * 100).round().clamp(1, 99);
  }

  String get stockBadgeLabel => stockStatus.labelForQty(stockQty);

  static bool isPurelyNumeric(String value) {
    return RegExp(r'^\d+$').hasMatch(value.trim());
  }

  Product copyWith({
    String? id,
    String? categoryId,
    String? brandId,
    String? name,
    String? slug,
    String? sku,
    String? barcode,
    String? brand,
    String? category,
    String? shortDescription,
    String? description,
    double? price,
    double? discountPrice,
    bool clearDiscountPrice = false,
    bool? isOnSale,
    bool? isFeatured,
    bool? isPromotion,
    bool? isNewArrival,
    bool? isFastSelling,
    String? imageUrl,
    List<String>? galleryUrls,
    List<String>? variations,
    bool? requiresPrescription,
    int? stockQty,
    String? packSize,
    String? unitOfMeasure,
    String? dosage,
    double? rating,
    int? reviewCount,
  }) {
    return Product(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      brandId: brandId ?? this.brandId,
      name: name ?? this.name,
      slug: slug ?? this.slug,
      sku: sku ?? this.sku,
      barcode: barcode ?? this.barcode,
      brand: brand ?? this.brand,
      category: category ?? this.category,
      shortDescription: shortDescription ?? this.shortDescription,
      description: description ?? this.description,
      price: price ?? this.price,
      discountPrice:
          clearDiscountPrice ? null : (discountPrice ?? this.discountPrice),
      isOnSale: isOnSale ?? this.isOnSale,
      isFeatured: isFeatured ?? this.isFeatured,
      isPromotion: isPromotion ?? this.isPromotion,
      isNewArrival: isNewArrival ?? this.isNewArrival,
      isFastSelling: isFastSelling ?? this.isFastSelling,
      imageUrl: imageUrl ?? this.imageUrl,
      galleryUrls: galleryUrls ?? this.galleryUrls,
      variations: variations ?? this.variations,
      requiresPrescription: requiresPrescription ?? this.requiresPrescription,
      stockQty: stockQty ?? this.stockQty,
      packSize: packSize ?? this.packSize,
      unitOfMeasure: unitOfMeasure ?? this.unitOfMeasure,
      dosage: dosage ?? this.dosage,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
    );
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    final parsedPrice = _parseDouble(json['price']) ?? 0.0;
    final parsedSale = _parseDouble(json['sale_price'] ?? json['discountPrice']);
    final hasValidSale =
        parsedSale != null && parsedSale > 0 && parsedSale < parsedPrice;
    final onSaleFlag = _parseStrictBool(json['is_on_sale']) || hasValidSale;

    final categoryObj = json['category'];
    final resolvedCategoryName = categoryObj is Map<String, dynamic>
        ? (categoryObj['name']?.toString().trim() ?? 'Pharmacy')
        : (json['category_name']?.toString().trim() ??
            (categoryObj is String &&
                    categoryObj.trim().isNotEmpty &&
                    !isPurelyNumeric(categoryObj)
                ? categoryObj.trim()
                : 'Pharmacy'));

    final resolvedCategoryId =
        (json['category_id'] ?? (categoryObj is Map ? categoryObj['id'] : null))
            ?.toString();

    final brandObj = json['brand'];
    String? resolvedBrandId =
        (json['brand_id'] ?? (brandObj is Map ? brandObj['id'] : null))
            ?.toString();

    String resolvedBrandName = '';
    if (brandObj is Map<String, dynamic>) {
      resolvedBrandName = (brandObj['name'] ?? '').toString().trim();
    } else if (json['brand_name'] != null) {
      resolvedBrandName = json['brand_name'].toString().trim();
    } else if (brandObj is String && brandObj.trim().isNotEmpty) {
      if (isPurelyNumeric(brandObj)) {
        resolvedBrandId ??= brandObj.trim();
      } else {
        resolvedBrandName = brandObj.trim();
      }
    } else if (brandObj is num) {
      resolvedBrandId ??= brandObj.toString();
    } else if (json['manufacturer'] != null) {
      resolvedBrandName = json['manufacturer'].toString().trim();
    }

    if (resolvedBrandName.isEmpty || isPurelyNumeric(resolvedBrandName)) {
      resolvedBrandName = '';
    }

    final primaryImage = _resolvePrimaryImageUrl(json);
    final gallery = _resolveGalleryUrls(json);

    final rxFlag = _parseStrictBool(
      json.containsKey('requires_prescription')
          ? json['requires_prescription']
          : json['requiresPrescription'],
    );

    final parsedStock = _parseStockInt(
      json.containsKey('stock_quantity')
          ? json['stock_quantity']
          : json['stockQty'],
    );

    final rawPackSize =
        (json['pack_size'] ?? json['packSize'] ?? '').toString().trim();
    final cleanPackSize = isPurelyNumeric(rawPackSize) ? '' : rawPackSize;

    final rawVariations = json['variations'];
    final parsedVariations = <String>[];
    if (rawVariations is List) {
      for (final entry in rawVariations) {
        if (entry is String && entry.trim().isNotEmpty) {
          parsedVariations.add(entry.trim());
        } else if (entry is Map<String, dynamic>) {
          final label = (entry['label'] ?? entry['name'] ?? '').toString().trim();
          if (label.isNotEmpty) parsedVariations.add(label);
        }
      }
    }

    return Product(
      id: (json['id'] ?? '').toString(),
      categoryId: resolvedCategoryId,
      brandId: resolvedBrandId,
      name: (json['name'] ?? '').toString().trim(),
      slug: (json['slug'] ?? '').toString().trim(),
      sku: (json['sku'] ?? '').toString().trim(),
      barcode: (json['barcode'] ?? '').toString().trim(),
      brand: resolvedBrandName,
      category: resolvedCategoryName,
      shortDescription: (json['short_description'] ?? '').toString().trim(),
      description: (json['description'] ??
              json['short_description'] ??
              'Authentic hospital-dispensed pharmacy item.')
          .toString()
          .trim(),
      price: parsedPrice,
      discountPrice: hasValidSale ? parsedSale : null,
      isOnSale: onSaleFlag && hasValidSale,
      isFeatured: _parseStrictBool(json['is_featured']),
      isPromotion: _parseStrictBool(json['is_promotion'] ?? json['is_featured']),
      isNewArrival: _parseStrictBool(json['is_new'] ?? json['is_new_arrival']),
      isFastSelling:
          _parseStrictBool(json['is_fast_selling'] ?? json['is_bestseller']),
      imageUrl: primaryImage,
      galleryUrls: gallery,
      variations: parsedVariations,
      requiresPrescription: rxFlag,
      stockQty: parsedStock,
      packSize: cleanPackSize,
      unitOfMeasure: (json['unit_of_measure'] ?? '').toString().trim(),
      dosage: (json['dosage'] ?? '').toString().trim(),
      rating: _parseDouble(json['rating']) ?? 4.7,
      reviewCount: _parseInt(json['review_count'] ?? json['reviewCount']) ?? 12,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'category_id': categoryId,
      'brand_id': brandId,
      'name': name,
      'slug': slug,
      'sku': sku,
      'barcode': barcode,
      'brand': brand,
      'category': category,
      'short_description': shortDescription,
      'description': description,
      'price': price,
      'sale_price': discountPrice,
      'is_on_sale': hasDiscount,
      'is_featured': isFeatured,
      'is_promotion': isPromotion,
      'is_new': isNewArrival,
      'is_fast_selling': isFastSelling,
      'image_url': imageUrl,
      'gallery_urls': galleryUrls,
      'variations': variations,
      'requires_prescription': requiresPrescription,
      'stock_quantity': stockQty,
      'pack_size': packSize,
      'unit_of_measure': unitOfMeasure,
      'dosage': dosage,
      'rating': rating,
      'review_count': reviewCount,
    };
  }

  static String _resolvePrimaryImageUrl(Map<String, dynamic> json) {
    final candidates = <dynamic>[
      json['primary_image_url'],
      json['image_url'],
      json['imageUrl'],
      json['thumbnail_url'],
      json['thumbnail'],
      json['featured_image'],
      json['cover_image'],
      json['image'],
    ];

    for (final candidate in candidates) {
      final extracted = _extractUrlFromDynamic(candidate);
      if (extracted.isNotEmpty) {
        return MediaUrlResolver.resolve(extracted);
      }
    }

    final fromPrimaryObj = _extractUrlFromDynamic(json['primary_image']);
    if (fromPrimaryObj.isNotEmpty) {
      return MediaUrlResolver.resolve(fromPrimaryObj);
    }

    for (final listKey in const ['images', 'media', 'gallery']) {
      final list = json[listKey];
      if (list is List && list.isNotEmpty) {
        Map<String, dynamic>? primaryItem;
        for (final entry in list) {
          if (entry is Map<String, dynamic> &&
              _parseStrictBool(entry['is_primary'])) {
            primaryItem = entry;
            break;
          }
        }
        final extracted = _extractUrlFromDynamic(primaryItem ?? list.first);
        if (extracted.isNotEmpty) {
          return MediaUrlResolver.resolve(extracted);
        }
      }
    }
    return '';
  }

  static List<String> _resolveGalleryUrls(Map<String, dynamic> json) {
    final urls = <String>[];
    for (final listKey in const ['images', 'media', 'gallery', 'gallery_urls']) {
      final list = json[listKey];
      if (list is List) {
        for (final entry in list) {
          final extracted = _extractUrlFromDynamic(entry);
          if (extracted.isNotEmpty) {
            final resolved = MediaUrlResolver.resolve(extracted);
            if (resolved.isNotEmpty && !urls.contains(resolved)) {
              urls.add(resolved);
            }
          }
        }
      }
    }
    return urls;
  }

  static String _extractUrlFromDynamic(dynamic value) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    if (value is Map<String, dynamic>) {
      for (final key in const [
        'url',
        'image_url',
        'full_url',
        'original_url',
        'thumbnail_url',
        'thumbnail',
        'image_path',
        'file_path',
        'path',
      ]) {
        final v = value[key];
        if (v is String && v.trim().isNotEmpty) {
          return v.trim();
        }
      }
    }
    return '';
  }

  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  static int _parseStockInt(dynamic value) {
    final parsed = _parseInt(value);
    if (parsed == null || parsed < 0) return 0;
    return parsed;
  }

  static bool _parseStrictBool(dynamic value) {
    if (value == true || value == 1) return true;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      return normalized == '1' || normalized == 'true';
    }
    return false;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Product &&
            runtimeType == other.runtimeType &&
            id == other.id;
  }

  @override
  int get hashCode => id.hashCode;
}
