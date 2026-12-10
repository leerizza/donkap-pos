# Inventory: stock ledger, average cost, units, restock advice

## Stock ledger (`stock_movements` box, `StockMovementModel` typeId 10)

Every change of a **tracked** product's stock writes one movement in the same journal
record as the stock change itself, so stock and history can never disagree.

| Type | Written by | referenceId |
|---|---|---|
| Saldo awal (`opening`) | first count: new product with stock, tracking switched on, opname of an untracked product, start-up migration | operation id, or `ledger-start` |
| Penjualan (`sale`) | `CheckoutRepository.commitSale` | transaction id |
| Batal jual (`saleReversal`) | `VoidSaleRepository.voidSale` | `void-<txid>` |
| Barang masuk (`purchase`) | `PurchaseRepository.commitPurchase` | `purchase-<id>` |
| Retur ke supplier (`purchaseReturn`), Rusak, Kedaluwarsa, Penyesuaian | `StockAdjustmentRepository.commitStockChange` | request operation id |
| Penyesuaian from the product form / Excel import | `productWrites` | `product-<uuid>` / `import-<uuid>` |

Each movement stores delta, stock before and after, time, reason and the unit cost at
that moment. Movement id = `<referenceId>:<productId>`, so a retried operation
overwrites the same record instead of adding a second one.

Untracked products have no movements (their stock is not counted).

### Opening balance
History did not exist before Phase 3. `StockLedgerMigration` runs once at start-up and
after a restore: every tracked product with stock ≠ 0 and no movement gets one
`Saldo awal` movement (0 → current stock, reason "Saldo awal saat riwayat stok mulai
dicatat"). No earlier history is invented from old sales.

## Weighted average cost (`AverageCost.after`)

On every purchase line with a price:

    new cost = (stock before × cost before + qty × purchase price) / (stock before + qty)

rounded to whole rupiah. Example: 10 @ 10.000 + 10 @ 12.000 → 11.000.

- unknown old cost (0) or stock ≤ 0 → the purchase price;
- line without a price → stock added, cost unchanged.

Migration: the `costPrice` products already had is taken as the current average; no
recalculation from old purchases. Past profit is never recalculated: each sale keeps
its own `costPrice` snapshot.

## Multiple units (`Product.unit`, `Product.extraUnits`)

Stock is always counted in the base unit (`unit`, empty = "pcs"). Extra units (Pak,
Dus, Renteng, Lusin, Karton, custom) each have a conversion `size`, optional own
barcode and optional own price for one whole unit.

- Scanning a unit barcode adds `size` base units to the cart / purchase.
- Line total (`Product.lineTotal`): whole priced units first, largest first, the rest
  at the normal/grosir price. A unit price is only used if it is cheaper than the
  plain price. Totals stay whole rupiah (no price division).
- Legacy `packName`/`packSize` products keep working: they appear as one unit. The
  product form writes the first extra unit back into `packName`/`packSize`.
- Barcodes (product and units) must be unique across all products.

Weight-based products (kg with decimals) are **not** supported: stock and cart
quantities are integers. Doing so needs decimal quantities in cart, sale items,
ledger and opname — a separate decision.

## Restock advice (`RestockAdvice.compute`)

Plain arithmetic on local data, no prediction service. Shown in "Saran belanja" with
the rule printed on each tab.

- Sales speed = pcs sold in the last 30 days (cancelled sales excluded) ÷ 30.
- Perlu dibeli: tracked products that are sold out, at or below
  `AppConstants.lowStockThreshold`, or that last fewer than 7 days.
- Suggested quantity = speed × 21 days − stock, rounded up to whole first unit
  (e.g. Dus); products without sales in 30 days get no number ("Belum ada data").
- Paling laku: top 10 by pcs sold in 30 days.
- Jarang laku: tracked products with stock and no sale in 30 days.
