# Implementation progress

## Phase 1 — Transaction integrity & data safety: implemented, awaiting review

| Item | Status | Where |
|---|---|---|
| P0.1 Checkout orchestration | Done — journaled `commitSale`, stable operation id, success only after commit | `billing/domain/usecases/complete_checkout.dart`, `billing/data/repositories/checkout_repository_impl.dart`, `checkout_bloc.dart` |
| P0.2 Stock tracking | Done — `Product.trackStock`, migration, `StockRules`, no clamping | `product/domain/stock_rules.dart`, `product/data/stock_tracking_migration.dart` |
| P0.3 Purchase | Done — journaled `commitPurchase`, stable id | `purchase/data/repositories/purchase_repository_impl.dart` |
| P0.4 Void | Done — once only, conditional stock return, kasbon closed not deleted, refund recorded | `transaction/data/repositories/void_sale_repository_impl.dart` |
| P0.5 Backup/restore | Done — full validation, safety copy, rollback, crash recovery; backup v4; not encrypted (stated in UI) | `core/data/backup_codec.dart`, `core/utils/backup_service.dart` |
| P0.6 Money | Partly — rounding rules + discount rounding + "Perkiraan" profit labels; integer migration planned | `docs/DATA_MIGRATION.md` |
| P0.7 Signing | Done — release build fails without valid signing | `android/app/build.gradle.kts` |

## Remaining risks after Phase 1
1. Stock opname (adjustment + product) and "Tambah stok" are not journaled and write
   from bloc state. To move onto the journal with the inventory ledger (Phase 3.3), or
   earlier if preferred.
2. Kasbon payments save from the DebtBloc in-memory list (stale-list overwrite possible,
   mitigated by reloads).
3. Money still stored as `double` (plan in DATA_MIGRATION.md).
4. Unknown vs zero cost not yet distinguishable in data.
5. No physical-device verification of this build yet.
6. ~~The "review untracked products" prompt is not shown~~ — done in Phase 2 (Produk banner + filter).

## Phase 2 — UI/UX refinement: implemented, awaiting review

Before/after screenshots (360dp, rendered from real widgets): `docs/screenshots/phase2/`.
Rules: `docs/DESIGN_SYSTEM.md`.

| Item | Status | Where |
|---|---|---|
| Rounding via tokens | Done — `AppRadius` 10/14/20 → 6/8/12, pills removed | `core/theme/app_theme.dart` |
| Font fallback bug | Fixed — theme text styles had no family; body text used the system font | `AppTheme.lightTheme` |
| Prohibited styling | Removed — gradients (checkout total, Kasbon total, shop avatar), glass chip, pastel icon boxes, gold rank badge | checkout, debt list, more, home, report |
| Kasir | Compact header; search + camera toggle in one row; flat cart rows with total, unit price, grosir price and hint; sticky Bayar bar | `home_page.dart` |
| Scanner | Continuous camera scan with 1.8s duplicate guard; flash; permission-denied state with retry; manual barcode entry (Kasir search sheet and scanner page); unknown barcode → "Daftarkan"; **USB/Bluetooth HID scanner** input on Kasir | `home_page.dart`, `product_picker_sheet.dart`, `scanner_page.dart` |
| Checkout | Flat large total; QRIS and transfer labelled "dicatat manual"; quick cash kept; loading/error states from Phase 1 | `checkout_page.dart` |
| Produk | Two-line rows: name, price, category · barcode, stock state; "Stok tidak dihitung" filter; migration review banner | `product_list_page.dart` |
| Laporan | Penjualan, Laba kotor, Pengeluaran, Estimasi laba operasional, transaksi, **Kas masuk** (tunai/QRIS/transfer + pelunasan kasbon), Kasbon belum dibayar. Kasbon sales are not cash; repayments are not sales; purchases are not expenses | `transaction/domain/report_summary.dart`, `sales_report_page.dart` |
| Kasbon | Flat total; rows show nama, sisa, pembayaran terakhir | `debt_list_page.dart`, `CustomerDebt.lastPayment` |
| Accessibility | 44–48dp targets in stepper/search/camera; tooltips on all icon-only buttons; layout test at 320/360/390/412dp + 130% text | `test/screens/render_screens_test.dart` |
| Bug found by layout test | FABs on tab pages shared a Hero tag (assertion on navigation in debug) → `heroTag: null` | 4 pages |

### Not done in Phase 2
- Opening Android app settings from the permission message needs a new plugin; the
  message tells the user the path instead.
- Product form, stock opname, purchase and expense forms only got the shared token and
  component changes, no layout rework.
- Screens were verified on rendered widgets in tests; the device check of this build is
  listed in TEST_REPORT.md.

## Phases 3–5
Not started. Waiting for review of Phase 2.
