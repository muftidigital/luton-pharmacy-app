import 'package:flutter/foundation.dart';

import '../core/api_config.dart';

typedef BrandDto = Brand;

@immutable
class Brand {
  const Brand({
    required this.id,
    required this.name,
    required this.slug,
    this.logoUrl,
    this.productCount = 0,
  });

  final String id;
  final String name;
  final String slug;
  final String? logoUrl;
  final int productCount;

  factory Brand.fromJson(Map<String, dynamic> json) {
    final name = (json['name'] ?? '').toString().trim();
    final slug = (json['slug'] ??
            name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-'))
        .toString();

    final resolvedLogo = ApiConfig.resolveAssetUrl(
      (json['logo_url'] ?? json['logo'] ?? json['image'])?.toString(),
    );

    return Brand(
      id: (json['id'] ?? slug).toString(),
      name: name,
      slug: slug,
      logoUrl: resolvedLogo.isNotEmpty ? resolvedLogo : null,
      productCount: _parseInt(json['products_count'] ?? json['product_count']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'slug': slug,
      'logo_url': logoUrl,
      'products_count': productCount,
    };
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Brand && runtimeType == other.runtimeType && id == other.id;
  }

  @override
  int get hashCode => id.hashCode;
}
