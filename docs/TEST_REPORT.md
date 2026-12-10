# Test report — Phase 1 (2026-12-11)

Environment: macOS, Flutter 3.38.7, `flutter test` (Dart VM). Integration tests use a
fresh Hive database in the system temp folder per test (`test/helpers/temp_hive.dart`);
no real merchant data is touched.

## Results

| Command | Result |
|---|---|
| `flutter test` | **51 passed, 0 failed** |
| `flutter analyze` | 0 errors, 0 warnings (infos only, pre-existing style lints) |
| `dart format` (changed files) | applied |
| `flutter build apk --debug --target-platform android-arm` | built |
| Release signing guard (`DONKAP_KEY_PROPERTIES=/nonexistent ... assembleRelease --dry-run`) | build refused with explicit message; debug build unaffected |

## New tests (Phase 1)

`test/integration/checkout_integrity_test.dart`
- complete sale: transaction, absolute stock, invoice number, cost snapshot
- tracked product at stock 0 rejected ("… sudah habis.")
- oversell rejected with exact remaining count, stock unchanged (no clamp)
- untracked product sells, stock unchanged
- stale cart: second sale re-validated against stored stock
- duplicate submission of one operation id → one sale, one deduction, counter +1
- kasbon stored with the sale
- payment validation before any write
- kasbon write fails mid-operation, app restarted → journal recovery completes the sale
- retry after a failed apply does not deduct twice

`test/integration/void_purchase_integrity_test.dart`
- repeated void rejected; stock restored once; reason and cost snapshot kept
- void of a partly repaid kasbon: payments kept, kasbon closed, refund = repaid
- legacy sale (no `stockDeducted`) restores stock
- untracked product not restocked on void
- purchase: stock up, cost updated, duplicate ignored; empty cost keeps old cost;
  untracked product starts tracking; crash mid-purchase recovered on restart

`test/integration/migration_backup_test.dart`
- legacy products: stock > 0 tracked, 0 untracked, runs once, other fields intact
- truncated backup rejected, data untouched
- invalid values all reported (negative price, duplicate id, wrong type), nothing written
- newer-version backup rejected with clear message
- v1 backup restored (+ migration afterwards)
- v4 export → restore round trip
- write error during restore → previous data restored
- crash during restore → previous data restored on restart

`test/unit/billing_bloc_test.dart` (+3): sold-out message, untracked beyond stock,
percent discount rounded to whole rupiah.

## Phase 2 additions (60 tests, all passing)

`test/unit/report_summary_test.dart`
- kasbon sale counts as sales but not cash; repayment counts as cash, not sales
- voided sales and cancelled kasbon left out of sales, cash and outstanding
- operating profit = gross profit − expenses; unknown cost marks the figure as estimate
- sales outside the period ignored

`test/screens/render_screens_test.dart` (5 runs: 320, 360, 390, 412dp and 360dp at 130%
text): opens Kasir (empty and with a wholesale cart), Pembayaran, Produk, Tambah produk,
Laporan, Kasbon, Kasbon pelanggan, Lainnya, Barang masuk, Detail transaksi, Stock
opname, Pengeluaran with seeded data. Fails on any overflow or framework error. Found
and fixed: stat tiles overflowing in Laporan, shared FAB Hero tag.

Not covered by automated tests: HID scanner key handling, camera permission flow,
scanner page manual entry (need a device or a fake camera).

## Not tested yet

- Physical device run of this build (the phone was locked during this session).
- Interaction tests for checkout/void screens (layout is covered).
- Receipt printer failure, license verification, Excel import, cash closing,
  weighted average cost, multi-unit (later phases).
- Power-loss durability (cannot be simulated in unit tests; see TRANSACTION_INTEGRITY.md).
