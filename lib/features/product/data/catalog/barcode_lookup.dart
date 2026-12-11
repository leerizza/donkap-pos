import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../../../../core/data/hive_database.dart';

/// A product name suggested for an unknown barcode. Only a suggestion: the
/// user decides whether to use it; price and stock never come from here.
class BarcodeSuggestion {
  final String name;
  final String category;
  final String source;

  const BarcodeSuggestion(
      {required this.name, this.category = '', required this.source});
}

/// Looks up a barcode in Open Food Facts (open data, ODbL). Only the barcode
/// is sent. Results (also "not found") are cached locally for 30 days, so
/// scanning the same code again works offline and adds no traffic.
/// See docs/BARCODE_CATALOG.md.
class BarcodeLookup {
  static const enabledKey = 'online_barcode_lookup';
  static const _cachePrefix = 'off:';
  static const _cacheDays = 30;
  static const source = 'Open Food Facts';

  /// Replaced in tests.
  final Future<String?> Function(Uri uri) fetch;

  BarcodeLookup({Future<String?> Function(Uri uri)? fetch})
      : fetch = fetch ?? _httpGet;

  static bool get enabled =>
      HiveDatabase.settingsBox.get(enabledKey, defaultValue: true) as bool;
  static Future<void> setEnabled(bool v) =>
      HiveDatabase.settingsBox.put(enabledKey, v);

  /// Null when lookup is off, the code is not an EAN/UPC, the product is
  /// unknown, or the phone is offline.
  Future<BarcodeSuggestion?> lookup(String barcode) async {
    final code = barcode.trim();
    if (!enabled || !RegExp(r'^\d{8,14}$').hasMatch(code)) return null;

    final cached = HiveDatabase.settingsBox.get('$_cachePrefix$code');
    if (cached is Map &&
        DateTime.now().millisecondsSinceEpoch - (cached['at'] as int) <
            const Duration(days: _cacheDays).inMilliseconds) {
      final name = cached['name'] as String? ?? '';
      return name.isEmpty
          ? null
          : BarcodeSuggestion(
              name: name,
              category: cached['category'] as String? ?? '',
              source: source);
    }

    final String? body;
    try {
      body = await fetch(Uri.https('world.openfoodfacts.org',
          '/api/v2/product/$code.json', {
        'fields': 'product_name,product_name_id,brands,quantity,categories_tags'
      }));
    } catch (_) {
      return null; // offline or server error: not cached, try again later
    }
    if (body == null) return null;
    final suggestion = parse(body);
    await HiveDatabase.settingsBox.put('$_cachePrefix$code', {
      'at': DateTime.now().millisecondsSinceEpoch,
      'name': suggestion?.name ?? '',
      'category': suggestion?.category ?? '',
    });
    return suggestion;
  }

  static BarcodeSuggestion? parse(String body) {
    final Object? json;
    try {
      json = jsonDecode(body);
    } catch (_) {
      return null;
    }
    if (json is! Map || json['status'] != 1 || json['product'] is! Map) {
      return null;
    }
    final p = json['product'] as Map;
    String text(String k) => (p[k] is String ? p[k] as String : '').trim();

    var name = text('product_name_id');
    if (name.isEmpty) name = text('product_name');
    if (name.isEmpty) return null;
    name = name.replaceAll(RegExp(r'\s+'), ' ');
    final brand = text('brands').split(',').first.trim();
    if (brand.isNotEmpty &&
        !name.toLowerCase().contains(brand.toLowerCase())) {
      name = '${_title(brand)} $name';
    }
    final qty = text('quantity');
    if (qty.isNotEmpty &&
        RegExp(r'\d').hasMatch(qty) &&
        !RegExp(r'^1\s*(pcs|pc)$', caseSensitive: false).hasMatch(qty) &&
        !name.toLowerCase().replaceAll(' ', '').contains(
            qty.toLowerCase().replaceAll(' ', ''))) {
      name = '$name $qty';
    }

    final tags = (p['categories_tags'] is List)
        ? (p['categories_tags'] as List).whereType<String>().toList()
        : const <String>[];
    // Exact tags: "en:plant-based-foods-and-beverages" is on noodles too.
    final category = tags.contains('en:beverages')
        ? 'Minuman'
        : tags.any((t) => t == 'en:snacks' || t.endsWith('-snacks'))
            ? 'Snack'
            : tags.any((t) => t.contains('food'))
                ? 'Makanan'
                : '';
    return BarcodeSuggestion(name: name, category: category, source: source);
  }

  static String _title(String s) => s
      .split(' ')
      .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
      .join(' ');

  static SecurityContext? _context;

  /// Android 6 does not trust Let's Encrypt's ISRG Root X1, which signs
  /// openfoodfacts.org: add it, only for this client.
  static Future<SecurityContext> _securityContext() async {
    if (_context != null) return _context!;
    final ctx = SecurityContext(withTrustedRoots: true);
    try {
      final pem = await rootBundle.load('assets/certs/isrg_root_x1.pem');
      ctx.setTrustedCertificatesBytes(pem.buffer.asUint8List());
    } catch (_) {
      // Already trusted by the system (newer Android): keep the defaults.
    }
    return _context = ctx;
  }

  static Future<String?> _httpGet(Uri uri) async {
    final client = HttpClient(context: await _securityContext())
      ..connectionTimeout = const Duration(seconds: 6)
      ..userAgent = 'DonkapPOS/1.0 (Android; offline-first POS)';
    try {
      final req = await client.getUrl(uri);
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode == 404) return '{"status":0}';
      if (res.statusCode != 200) throw HttpException('${res.statusCode}');
      return await res
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 8));
    } finally {
      client.close(force: true);
    }
  }
}
