# Product audit — validated against the working tree (2026-12-11)

Baseline: commit `0fbc369`, clean working tree. Each finding of the preliminary
audit was checked in code before Phase 1 changes.

## Confirmed findings

| # | Finding | Evidence (before Phase 1) |
|---|---------|---------------------------|
| P0.1 | Checkout fired independent stock / transaction / kasbon events, cleared the cart and showed success without awaiting persistence | `checkout_page.dart` `_complete()` dispatched `applyStockDelta`, `SaveTransactionEvent`, `AddDebt`, `ClearCartEvent` then `setState(_completed)` |
| P0.1 | Invoice number incremented in a separate write before the sale was saved | `_nextInvoiceNumber()` wrote `invoice_counter` immediately |
| P0.2 | Oversell check only when `stock > 0`; deductions silently clamped at 0 | `billing_bloc.dart`, `stock_sync.dart` `clamp(0, 1 << 31)` |
| P0.2 | Checkout validated only the cart snapshot, never persisted stock | cart holds a `Product` copy from when it was added |
| P0.3 | Purchase saved the record and updated products independently from bloc snapshots | `purchase_form_page.dart` `_save()` |
| P0.4 | Void restored stock unconditionally (also for sales that never deducted), could be dispatched twice, and **deleted** the kasbon including payment history | `transaction_detail_page.dart`, `RemoveDebtsOfTransaction` |
| P0.5 | Restore cleared live boxes, then wrote record by record; an error midway left partial data; validation was only "is it JSON with a known version" | `backup_service.dart` `_restoreData()` |
| P0.6 | Money is `double`; percent discounts produced fractional rupiah | `billing_state.dart` |
| P0.6 | Unknown cost (0) and real zero cost are indistinguishable; reports showed profit as final | `Product.costPrice`, `TransactionItem.costPrice` |
| P0.7 | Release builds silently fell back to debug signing when `key.properties` was missing | `android/app/build.gradle.kts` |

## Findings no longer applicable / adjusted

- None of the P0 findings were already fixed.
- The plan expected a project README describing the app; the README is still the
  original generic English template (does not mention kasbon, Android 6, signing).
  Left for Phase 2 documentation.

## Additional issues found

1. **Product edit lost updates**: saving the product form wrote back the stock value
   from when the form was opened, erasing sales made meanwhile. Fixed in Phase 1.
2. **Typed Hive boxes cannot be looked up by name without their type**
   (`Hive.box('products')` throws when opened as `Box<ProductModel>`). Found by the
   new integration tests; would have broken every journaled operation on device.
   Fixed (`HiveDatabase.boxByName`).
3. `SaveTransactionEvent` / `DeleteTransactionEvent` were unused but allowed writing or
   deleting sales outside any integrity checks. Removed.
4. `.claude/agents/flutter-pos-dev.md` and `.claude/skills/build-install.md` were stale
   (old typeIds, "clamp stock" rule, `flutter install` which refuses API 23). Updated.
5. Stock opname and "Tambah stok" in the product list still change stock with single
   writes from bloc state and, for opname, two boxes (adjustment + product). Not
   journaled yet — see remaining risks in `IMPLEMENTATION_PROGRESS.md`.
6. Kasbon repayments are saved from the DebtBloc in-memory list. A stale list could
   overwrite a cancellation made elsewhere; mitigated by reloading DebtBloc after
   every void. Remaining risk.
