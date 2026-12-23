import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/category.dart';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import 'product_image_box.dart';

/// Full-featured live search overlay with instant medicine suggestions,
/// therapeutic-class/symptom keyword expansion, category/brand pills,
/// and same-class alternative medicine recommendations.
class SearchSuggestionsSheet extends ConsumerStatefulWidget {
  const SearchSuggestionsSheet({
    super.key,
    this.initialQuery = '',
  });

  final String initialQuery;

  static Future<void> show(BuildContext context, {String initialQuery = ''}) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => SearchSuggestionsSheet(initialQuery: initialQuery),
      ),
    );
  }

  @override
  ConsumerState<SearchSuggestionsSheet> createState() =>
      _SearchSuggestionsSheetState();
}

class _SearchSuggestionsSheetState
    extends ConsumerState<SearchSuggestionsSheet> {
  late final TextEditingController _controller;

  /// Therapeutic synonym map so typing symptoms or brand names suggests
  /// both exact matches and clinical subclass alternatives.
  static const Map<String, List<String>> _therapeuticSynonyms = {
    'pain': ['paracetamol', 'adol', 'panadol', 'ibuprofen', 'gofen', 'brustan', 'diclofenac', 'antiinflammatory', 'analgesic', 'fever', 'headache'],
    'headache': ['paracetamol', 'adol', 'panadol', 'ibuprofen', 'gofen', 'brustan', 'pain'],
    'fever': ['paracetamol', 'adol', 'panadol', 'calpol', 'ibuprofen', 'suppository'],
    'cold': ['flu', 'cough', 'cetirizine', 'antihistamine', 'sinus', 'syrup', 'lozenge', 'panadol cold'],
    'flu': ['cold', 'cough', 'panadol', 'antihistamine', 'vitamin c', 'zinc'],
    'allergy': ['antihistamine', 'cetirizine', 'loratadine', 'chlorpheniramine', 'rash', 'itch'],
    'stomach': ['antacid', 'rennie', 'omeprazole', 'gut', 'acid', 'ulcer', 'bioflor', 'probiotic', 'diarrhea'],
    'ulcer': ['antacid', 'rennie', 'omeprazole', 'esomeprazole', 'gut', 'stomach'],
    'acid': ['antacid', 'rennie', 'omeprazole', 'gut', 'peppermint'],
    'worm': ['abz', 'albendazole', 'antiparasitic', 'deworm'],
    'vitamin': ['supplement', 'pregnacare', 'wellwoman', 'pentasure', 'iron', 'tot hema', 'calcium', 'zinc', 'omega'],
    'iron': ['tot hema', 'ranferon', 'folic', 'pregnacare', 'blood', 'anaemia'],
    'pregnancy': ['pregnacare', 'folic', 'iron', 'calcium', 'mother'],
    'skin': ['cream', 'lotion', 'cerave', 'aqueous', 'cleanser', 'zelaton', 'topical', 'moisturizing'],
    'bp': ['blood pressure', 'monitor', 'machine', 'device', 'cvs', 'heart'],
    'device': ['bp', 'thermometer', 'glucometer', 'monitor', 'machine', 'oximeter'],
    'joint': ['patojoint', 'cartimove', 'osteobiflex', 'calcium', 'antiinflammatory'],
  };

  static const List<String> _popularSearches = [
    'Pain & Fever',
    'Cold & Flu',
    'Stomach & Acid',
    'Vitamins & Iron',
    'Skin Care',
    'Dewormer (ABZ)',
    'BP Monitor',
    'Joint Care',
  ];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Set<String> _expandedTerms(String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    final terms = <String>{};
    if (q.isEmpty) return terms;
    terms.add(q);
    for (final token in q.split(RegExp(r'[\s,&/]+'))) {
      if (token.length >= 2) terms.add(token);
      for (final entry in _therapeuticSynonyms.entries) {
        if (token.contains(entry.key) ||
            entry.key.contains(token) ||
            entry.value.any((v) => v.contains(token))) {
          terms.add(entry.key);
          terms.addAll(entry.value);
        }
      }
    }
    return terms;
  }

  void _openShopWithQuery(String query) {
    Navigator.of(context).pop();
    context.push('/shop?q=${Uri.encodeQueryComponent(query.trim())}');
  }

  void _openCategory(Category cat) {
    Navigator.of(context).pop();
    context.push(
      '/shop?categoryId=${Uri.encodeQueryComponent(cat.id)}&categoryName=${Uri.encodeQueryComponent(cat.name)}',
    );
  }

  void _openProduct(Product product) {
    Navigator.of(context).pop();
    context.push('/product/${product.id}');
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final inStock = catalog.inStockProducts;
    final raw = _controller.text.trim();
    final lower = raw.toLowerCase();

    // 1. Direct product matches (exact name / description / SKU / category)
    final directMatches = lower.isEmpty
        ? <Product>[]
        : inStock.where((p) {
            final hay =
                '${p.name} ${p.description} ${p.category} ${p.brand} ${p.sku} ${p.dosage}'
                    .toLowerCase();
            return hay.contains(lower) ||
                lower
                    .split(RegExp(r'\s+'))
                    .where((t) => t.length >= 2)
                    .every((t) => hay.contains(t));
          }).toList();

    final directIds = directMatches.map((p) => p.id).toSet();

    // 2. Therapeutic Subclass & Alternative Medicines (same categoryId OR synonym hit)
    final matchedCategoryIds = directMatches
        .map((p) => p.categoryId)
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet();
    final expanded = _expandedTerms(raw);

    final alternatives = lower.isEmpty
        ? <Product>[]
        : inStock.where((p) {
            if (directIds.contains(p.id)) return false;
            if (p.categoryId != null &&
                matchedCategoryIds.contains(p.categoryId)) {
              return true;
            }
            final hay =
                '${p.name} ${p.description} ${p.category} ${p.dosage}'
                    .toLowerCase();
            return expanded.any((term) => term.length >= 3 && hay.contains(term));
          }).take(8).toList();

    // 3. Matching Categories
    final matchingCategories = lower.isEmpty
        ? catalog.categories
        : catalog.categories.where((c) {
            final name = c.name.toLowerCase();
            return name.contains(lower) ||
                expanded.any((t) => t.length >= 3 && name.contains(t));
          }).toList();

    // 4. Autocomplete text suggestions from real product names
    final textSuggestions = lower.length < 2
        ? const <String>[]
        : directMatches
            .map((p) => p.name)
            .toSet()
            .take(5)
            .toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: LutonColors.inkPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: LutonColors.hairline),
        ),
        title: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: TextField(
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            onSubmitted: (val) {
              if (val.trim().isNotEmpty) _openShopWithQuery(val);
            },
            decoration: InputDecoration(
              hintText: 'Search medicine, symptom, or alternative...',
              hintStyle: const TextStyle(
                fontSize: 13.5,
                color: LutonColors.inkMuted,
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              suffixIcon: _controller.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 19),
                      onPressed: () {
                        _controller.clear();
                        setState(() {});
                      },
                    )
                  : null,
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
        children: [
          if (lower.isEmpty) ...[
            const Text(
              'Popular Searches & Symptoms',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _popularSearches.map((term) {
                return ActionChip(
                  avatar: const Icon(
                    Icons.search_rounded,
                    size: 15,
                    color: LutonColors.primaryGreen,
                  ),
                  label: Text(
                    term,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: LutonColors.hairline),
                  onPressed: () {
                    _controller.text = term.split(' ').first;
                    setState(() {});
                  },
                );
              }).toList(),
            ),
            if (matchingCategories.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text(
                'Browse Categories',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: LutonColors.inkPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: matchingCategories.map((cat) {
                  return ActionChip(
                    avatar: const Icon(
                      Icons.category_outlined,
                      size: 15,
                      color: LutonColors.primaryGreenDark,
                    ),
                    label: Text(
                      cat.name,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    backgroundColor: LutonColors.primaryGreenTint,
                    side: BorderSide.none,
                    onPressed: () => _openCategory(cat),
                  );
                }).toList(),
              ),
            ],
          ] else ...[
            // Quick text suggestions
            if (textSuggestions.isNotEmpty) ...[
              Material(
                color: Colors.white,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: LutonColors.hairline),
                ),
                child: Column(
                  children: textSuggestions
                      .map(
                        (s) => ListTile(
                          dense: true,
                          visualDensity: const VisualDensity(vertical: -2),
                          leading: const Icon(
                            Icons.north_west_rounded,
                            size: 16,
                            color: LutonColors.inkMuted,
                          ),
                          title: Text(
                            s,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.8,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onTap: () => _openShopWithQuery(s),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Matching categories strip
            if (matchingCategories.isNotEmpty) ...[
              const Text(
                'Matching Categories',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: LutonColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: matchingCategories.map((cat) {
                  return ActionChip(
                    label: Text(
                      cat.name,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: LutonColors.primaryGreenDark,
                      ),
                    ),
                    backgroundColor: LutonColors.primaryGreenTint,
                    side: BorderSide.none,
                    onPressed: () => _openCategory(cat),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
            ],

            // Direct Product Matches
            Row(
              children: [
                Text(
                  'Matching Medicines (${directMatches.length})',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: LutonColors.inkPrimary,
                  ),
                ),
                const Spacer(),
                if (directMatches.isNotEmpty)
                  TextButton(
                    onPressed: () => _openShopWithQuery(raw),
                    child: const Text('See All'),
                  ),
              ],
            ),
            if (directMatches.isEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: LutonColors.hairline),
                ),
                child: Text(
                  'No exact title match for "$raw". Check the similar therapeutic alternatives below or ask our pharmacist.',
                  style: const TextStyle(
                    fontSize: 12.2,
                    color: LutonColors.inkSecondary,
                  ),
                ),
              )
            else
              ...directMatches.take(6).map(
                    (product) => _SuggestionProductTile(
                      product: product,
                      onTap: () => _openProduct(product),
                      onAdd: () {
                        ref.read(cartProvider.notifier).addItem(product);
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text('${product.name} added to cart'),
                            ),
                          );
                      },
                    ),
                  ),

            // Similar Subclass & Alternative Medicines
            if (alternatives.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Row(
                children: [
                  Icon(
                    Icons.swap_horiz_rounded,
                    size: 17,
                    color: LutonColors.primaryGreen,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Similar Class & Alternative Medicines',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: LutonColors.inkPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ...alternatives.map(
                (product) => _SuggestionProductTile(
                  product: product,
                  isAlternative: true,
                  onTap: () => _openProduct(product),
                  onAdd: () {
                    ref.read(cartProvider.notifier).addItem(product);
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text('${product.name} added to cart'),
                        ),
                      );
                  },
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _SuggestionProductTile extends StatelessWidget {
  const _SuggestionProductTile({
    required this.product,
    required this.onTap,
    required this.onAdd,
    this.isAlternative = false,
  });

  final Product product;
  final VoidCallback onTap;
  final VoidCallback onAdd;
  final bool isAlternative;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isAlternative
              ? LutonColors.otcBadgeBorder
              : LutonColors.hairline,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: ProductImageBox(
                  imageUrl: product.imageUrl,
                  borderRadius: BorderRadius.circular(9),
                  padding: const EdgeInsets.all(4),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (isAlternative) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: LutonColors.primaryGreenTint,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Alternative',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: LutonColors.primaryGreenDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: LutonColors.inkPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${product.category} • ${product.requiresPrescription ? 'Rx Required' : 'OTC'} • In Stock (${product.stockQty})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: LutonColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatKsh(product.effectivePrice),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: LutonColors.accentRed,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              FilledButton(
                onPressed: onAdd,
                style: FilledButton.styleFrom(
                  backgroundColor: LutonColors.primaryGreen,
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: const Text(
                  '+ Add',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
