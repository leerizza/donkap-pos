# Data migration

All changes are additive. No TypeId or HiveField was renumbered or reused. Older
app versions are not supported after upgrade (they would ignore the new fields).

## Phase 1 fields

| Model (typeId) | HiveField | Field | Legacy value | Meaning |
|---|---|---|---|---|
| ProductModel (0) | 11 | `trackStockRaw` bool? | null | resolved once at start-up, see below |
| TransactionItemModel (2) | 6 | `stockDeducted` bool? | null | null = sale from before tracking existed |
| TransactionModel (3) | 11 | `refundAmountRaw` double? | null → 0 | money returned on cancel |
| DebtModel (5) | 8 | `cancelledAtMs` int? | null | kasbon closed because its sale was cancelled |

New box: `operation_journal` (untyped, empty except during an operation). No new TypeIds.
Next free TypeId stays **10**.

## Stock tracking migration (`StockTrackingMigration`)

Old behaviour: stock was enforced only while above 0; a product at 0 could be sold.
To keep every shop selling exactly as before on the first day:

- legacy product with stock > 0 → **tracked** (cannot be oversold anymore);
- legacy product with stock 0 → **not tracked** (still sellable, stock not counted).

The number of untracked products is stored in `settings['migration_untracked_products']`
so the UI can ask the owner to review them (UI prompt: Phase 2). Owners switch tracking
per product with "Hitung stok" in the product form. Recording a purchase for an
untracked product starts tracking it (shown in the purchase form before saving).

Runs once; products with an explicit flag are never changed.

## Backup format

Version 4 adds `trackStock`, `stockDeducted`, `refundAmount`, `cancelledAtMs`.
Versions 1–3 are still restored (missing fields = legacy values above; the stock
tracking migration then applies on the next start).

## Money: plan toward integer rupiah (not migrated yet)

Current storage is `double`. Rupiah has no subunit in practice, and all inputs are
whole numbers, so values stored so far are whole numbers except possible percent
discounts from before Phase 1.

Rules from Phase 1 on:

| Amount | Rule |
|---|---|
| Discount (percent) | `round()` half-up to whole rupiah, then capped at subtotal |
| Discount (nominal) | whole rupiah, capped at subtotal |
| Wholesale unit price | entered as whole rupiah; line total = unit × qty (exact) |
| Unit conversion (pack) | quantities are integer base units; no price division |
| Inventory cost | entered whole rupiah per base unit (weighted average in Phase 3 will round half-up per unit) |
| Gross profit | sum of stored snapshots; no recomputation from current cost |
| Kasbon payments / refunds | whole rupiah entered by the user |

Planned migration (Phase 3, needs approval): add `int` fields (e.g. `totalRp`) next to
the doubles, fill them with `round()` at start-up, read ints first, keep doubles for
backup compatibility for at least one release. Historical `TransactionItem.costPrice`
snapshots are copied, never recalculated.

Unknown vs zero cost: `costPrice == 0` currently means "unknown". Reports now label
profit as *Perkiraan* when any sale in the period lacks cost. A separate
`costKnown` flag is planned with the inventory costing work (Phase 3.4).
