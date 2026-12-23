/// Normalizes Laravel asset/image URLs against the Luton Hospital Pharmacy host.
abstract final class MediaUrlResolver {
  static const String hostOrigin = 'https://pharmacy.lutonhospital.co.ke';

  /// Rules:
  /// - Trims whitespace and rejects empty/null strings.
  /// - Preserves `https://` URLs (and upgrades same-host `http://` to `https://`).
  /// - Prefixes `/public/...` or `public/...` with `https://pharmacy.lutonhospital.co.ke/`.
  /// - Prefixes `/storage/...` or `storage/...` with `https://pharmacy.lutonhospital.co.ke/`.
  /// - Prefixes bare relative paths (e.g. `products/panadol.jpg`) with
  ///   `https://pharmacy.lutonhospital.co.ke/storage/`.
  static String resolve(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return '';

    if (trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('http://')) {
      if (trimmed.contains('pharmacy.lutonhospital.co.ke')) {
        return trimmed.replaceFirst('http://', 'https://');
      }
      return trimmed;
    }
    if (trimmed.startsWith('//')) {
      return 'https:$trimmed';
    }
    if (trimmed.startsWith('/public/') || trimmed.startsWith('/storage/')) {
      return '$hostOrigin$trimmed';
    }
    if (trimmed.startsWith('public/') ||
        trimmed.startsWith('storage/') ||
        trimmed.startsWith('uploads/') ||
        trimmed.startsWith('images/')) {
      return '$hostOrigin/$trimmed';
    }
    if (trimmed.startsWith('/')) {
      return '$hostOrigin$trimmed';
    }
    return '$hostOrigin/storage/$trimmed';
  }
}
