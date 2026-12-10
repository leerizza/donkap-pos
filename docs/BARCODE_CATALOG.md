# Shared barcode catalog — design only (Phase 3.8)

Goal: when a shop scans an unknown barcode, suggest a product name (and maybe a
category) so typing is faster. **Nothing here is implemented or downloaded.**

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
