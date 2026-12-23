import 'package:flutter/foundation.dart';

import '../core/media_url.dart';

typedef CategoryDto = Category;

@immutable
class Category {
  const Category({
    required this.id,
    this.parentId,
    required this.name,
    required this.slug,
    this.description = '',
    this.image,
    this.icon,
    this.sortOrder = 0,
    this.showInStorefront = true,
    this.children = const [],
  });

  final String id;
  final String? parentId;
  final String name;
  final String slug;
  final String description;
  final String? image;
  final String? icon;
  final int sortOrder;
  final bool showInStorefront;
  final List<Category> children;

  String? get imageUrl => image;

  factory Category.fromJson(Map<String, dynamic> json) {
    final name = (json['name'] ?? '').toString().trim();
    final slug = (json['slug'] ?? name.toLowerCase().replaceAll(' ', '-'))
        .toString();

    final resolvedImage = MediaUrlResolver.resolve(
      (json['image'] ?? json['image_url'])?.toString(),
    );

    final rawChildren = json['children'];
    final parsedChildren = rawChildren is List
        ? rawChildren
            .whereType<Map<String, dynamic>>()
            .map(Category.fromJson)
            .toList()
        : const <Category>[];

    return Category(
      id: (json['id'] ?? slug).toString(),
      parentId: json['parent_id']?.toString(),
      name: name,
      slug: slug,
      description: (json['description'] ?? '').toString().trim(),
      image: resolvedImage.isNotEmpty ? resolvedImage : null,
      icon: json['icon']?.toString(),
      sortOrder: _parseInt(json['sort_order']) ?? 0,
      showInStorefront: json.containsKey('show_in_storefront')
          ? _parseBool(json['show_in_storefront'])
          : true,
      children: parsedChildren,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'parent_id': parentId,
      'name': name,
      'slug': slug,
      'description': description,
      'image': image,
      'icon': icon,
      'sort_order': sortOrder,
      'show_in_storefront': showInStorefront,
      'children': children.map((c) => c.toJson()).toList(),
    };
  }

  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  static bool _parseBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final lower = value.toLowerCase();
      return lower == 'true' || lower == '1';
    }
    return false;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Category &&
            runtimeType == other.runtimeType &&
            id == other.id;
  }

  @override
  int get hashCode => id.hashCode;
}
