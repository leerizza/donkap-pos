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
6. The "review untracked products" prompt after migration is stored but not shown yet.

## Phases 2–5
Not started. Phase 2 (UI/UX refinement) waits for review of Phase 1.
Docs for later phases (FEATURE_GAP_ANALYSIS, DEVELOPMENT_ROADMAP, DESIGN_SYSTEM,
COMMERCIAL_PLAN) will be written when those phases start, so they match the code.
