# Barcode catalog (Phase 3.8)

Goal: when a shop scans an unknown barcode, suggest a product name (and maybe a
category) so typing is faster.

## Implemented: Open Food Facts lookup (approved by the owner, 2026-12-11)

`BarcodeLookup` (`product/data/catalog/barcode_lookup.dart`):
- only in "Tambah produk" with a barcode (from "Daftarkan", scan or typed); shows
  "Saran nama dari Open Food Facts" with a **Pakai** button — never fills fields by
  itself, never sets price or stock;
- sends only the barcode (`GET world.openfoodfacts.org/api/v2/product/<code>.json`,
  fields name/brand/quantity/categories), no shop or sales data;
- caches found and not-found results 30 days in `settings` (`off:<code>`); offline
  errors are not cached; works fully offline otherwise;
- switch "Cari nama produk online" in Lainnya (on by default);
- Android 6 does not trust Let's Encrypt ISRG Root X1: the official root
  (`assets/certs/isrg_root_x1.pem`, SHA-256 96:BC:EC:…:08:C6, valid to 2035) is added
  to this HTTP client only;
- data licence ODbL: attribution shown with each suggestion.

The repo `ariph007/api-product-indonesia` was checked and rejected: its server domain
no longer exists, the repo holds no data, has no licence, and its prices are random.

## Original design notes

## What exists now
Lookup is local only: `Product.barcode` and unit barcodes in the shop's own Hive
box. Unknown barcode → "Daftarkan" opens the product form with the barcode filled in.

## Proposed design
1. Local catalog box `barcode_catalog` (barcode → name, category, unit sizes), read
   only by the product form as a suggestion; never creates products by itself and
   never sets prices or stock.
2. Sources, in order of preference:
   - the shop's own products (already there);
   - a catalog file the owner imports explicitly (same flow as Excel import);
   - later, an optional online lookup.
3. Online lookup needs, before any work: approval (external service), a provider with
   a licence that allows this use, a privacy statement (only the barcode is sent, never
   sales or shop data), offline fallback, and cost limits.

## Not allowed without approval
- downloading or bundling third-party product datasets;
- scraping retailer sites;
- inventing product names for barcodes;
- sending shop data to any server.
