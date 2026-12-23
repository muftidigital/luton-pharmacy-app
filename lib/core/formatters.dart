import 'package:intl/intl.dart';

enum StockStatus {
  inStock,
  lowStock,
  outOfStock,
}

extension StockStatusLabel on StockStatus {
  String labelForQty(int qty) => switch (this) {
        StockStatus.inStock => 'In Stock ($qty)',
        StockStatus.lowStock => 'Low Stock ($qty left)',
        StockStatus.outOfStock => 'Sold Out',
      };
}

final NumberFormat _kshWholeFormat = NumberFormat('#,##0', 'en_KE');
final NumberFormat _kshDecimalFormat = NumberFormat('#,##0.00', 'en_KE');

/// Formats KES currency amounts as `KES 1,580` (matching pharmacy.lutonhospital.co.ke,
/// omitting `.00` for whole numbers).
String formatKsh(num value) {
  final rounded = value.roundToDouble();
  final isWhole = (value - rounded).abs() < 0.005;
  final formatted =
      isWhole ? _kshWholeFormat.format(rounded) : _kshDecimalFormat.format(value);
  return 'KES $formatted';
}

/// Computes integer discount percentage (`1..99`) only when `salePrice < price`.
int? discountPercent(double price, double? salePrice) {
  if (salePrice == null || salePrice <= 0 || price <= 0 || salePrice >= price) {
    return null;
  }
  final pct = (((price - salePrice) / price) * 100).round();
  return pct.clamp(1, 99);
}

StockStatus resolveStockStatus(int stockQty) {
  if (stockQty <= 0) return StockStatus.outOfStock;
  if (stockQty <= 5) return StockStatus.lowStock;
  return StockStatus.inStock;
}

abstract final class CurrencyFormatter {
  static String kes(num amount) => formatKsh(amount);
}
