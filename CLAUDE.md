# Donkap POS — CLAUDE.md

## Project Overview
Flutter offline-first POS (Point of Sale) app for small-medium retail shops.
Target platform: Android (primary, **min Android 6 / API 23**). iOS secondary.
Dart package: `billing_app` · Android applicationId: `id.donkap.pos` (do NOT change — a new id/signing key cannot update installed apps, and shops lose their Hive data on reinstall)

## Architecture
**Clean Architecture + Feature-First layout:**
```
lib/
├── core/              # Shared utilities, theme, DI, Hive init
│   ├── data/          # HiveDatabase (all box registrations here)
│   ├── error/         # Failure (abstract), CacheFailure
│   ├── theme/         # AppColors, AppRadius, AppTheme (bundled PlusJakartaSans font)
│   ├── usecase/       # UseCase<Result,Params> base + NoParams
│   ├── utils/         # AppFormatters, ReceiptService, BackupService, PrinterHelper, ExportService
│   └── widgets/       # app_widgets.dart — AppCard, StatTile, EmptyState, InfoBanner, MenuTile, QtyStepper, BottomActionBar, showAppSnack, showConfirmDialog…
└── features/
    ├── billing/       # Cart, checkout, receipt success, scanner — BillingBloc
    ├── product/       # CRUD inventory, harga modal — ProductBloc, StockRules (stock_rules.dart)
    ├── transaction/   # History, void, sales report & profit — TransactionBloc
    ├── debt/          # Kasbon (pay-later) per customer — DebtBloc
    ├── purchase/      # Barang masuk from suppliers (adds stock, updates harga modal) — PurchaseBloc
    ├── expense/       # Pengeluaran toko → laba bersih in report — ExpenseBloc
    ├── stock_opname/  # Opname, Tambah stok, rusak/retur — journaled CommitStockChange
    ├── inventory/     # Stock ledger (riwayat stok), opening-balance migration, restock advice
    ├── supplier/      # Supplier master — SupplierBloc, SupplierDirectory (links purchases)
    ├── cash/          # Kas harian: buka/tutup kasir — CashBloc
    ├── shop/          # Shop info & QRIS for receipts — ShopBloc
    └── settings/      # "Lainnya" tab, Bluetooth printer — PrinterBloc
```

Each feature: `domain/` (entities, repos, usecases) → `data/` (models, repo_impl) → `presentation/` (bloc, pages).

## Key Rules

### Code
- No comments unless the WHY is non-obvious
- No error handling for impossible scenarios
- Stock: never clamp to hide an invalid deduction. Tracked products (`Product.trackStock`) reject overselling via `StockRules.sellProblem`; untracked products are not checked or deducted. (Replaces the old "always clamp" rule — clamping silently hid oversells.)
- Sales, voids, purchases and kasbon payments go through the journaled repositories (`CheckoutRepository.commitSale`, `VoidSaleRepository.voidSale`, `PurchaseRepository.commitPurchase`, `DebtRepository.payCustomerDebt`). Never write stock/transactions/kasbon for these flows from widgets or by dispatching several bloc events; show success only after the repository returns. See docs/TRANSACTION_INTEGRITY.md
- Any new operation touching more than one box: compute absolute final values, then `OperationJournal.commit` inside `journal.run`
- Never delete sales or kasbon payment history; cancel with `voidedAt` / `cancelledAt`
- Currency display: `AppFormatters.rupiah(x)` (id_ID, no decimals) — never `toStringAsFixed(2)` for display
- Money input fields: `ThousandsInputFormatter()` + `AppFormatters.parseMoney(text)` (user types 50.000)
- UI text is Bahasa Indonesia. Use `AppColors`/`app_widgets.dart` components — no ad-hoc `Colors.red`, hex colors, or one-off cards
- Design for a 360×640dp screen (Galaxy J2 Prime): scrollable pages, primary action in `BottomActionBar`
- Never rebuild a `Product(...)` by hand — use `product.copyWith(...)` so cost, grosir and tracking fields aren't lost
- Typed boxes by name: `HiveDatabase.boxByName(name)` (plain `Hive.box(name)` throws on typed boxes)
- Money: whole rupiah; round percent results with `roundToDouble()`; see docs/DATA_MIGRATION.md before changing money storage
- Hive boxes return `List<XModel>` at runtime: don't use `firstWhere(orElse: () => entity)` on them (TypeError → grey screen in release); use `.where(...).firstOrNull ?? fallback`
- Cart prices: use `CartItem.unitPrice` (applies harga grosir via `Product.unitPriceFor(qty)`), never `product.price`
- Low-stock threshold: `AppConstants.lowStockThreshold` (= 5) — never hardcode the literal
- Visual rules: docs/DESIGN_SYSTEM.md — radius only via `AppRadius` (6/8/12), no gradients/glass/pastel icon boxes/nested cards; icon-only buttons need `tooltip`; tab-page FABs use `heroTag: null`
- Every tracked stock change writes a ledger entry (`StockLedger.entry`) in the same journal commit — use `CommitStockChangeUseCase` (opname, Tambah stok, rusak, retur) or `productWrites` (product save/import); never `productBox.put` a changed stock directly. See docs/INVENTORY.md
- Harga modal is a weighted average (`AverageCost.after`) updated only by barang masuk; sale items keep their own cost snapshot
- Weight products (`Product.soldByWeight`): stock and quantities are grams, price/cost per kg, `Product.lineTotal` rounds to Rp 100; show amounts with `product.qtyText`/`qtyWithUnit`, parse input with `product.parseQty`; sale/purchase lines carry `priceBasis` (1000) — never multiply `price × quantity` directly. Weight items open `showWeightSheet` (`addProductToCart`). See docs/DATA_MIGRATION.md
- Stock is in the base unit; extra units (`Product.extraUnits`, legacy `packName`/`packSize` via `Product.units`) only convert. Line totals: `Product.lineTotal(qty)` / `CartItem.total`; barcode lookup must check `Product.quantityForBarcode`
- Kas harian figures come from `CashSummary.compute` (QRIS/transfer never in the drawer); see docs/CASH_REGISTER.md
- Laporan figures come from `ReportSummary.compute` (sales ≠ kas masuk; kasbon repayments are cash, not sales; barang masuk is not an expense)

### Hive TypeIds (DO NOT REUSE)
| typeId | Class |
|--------|-------|
| 0 | ProductModel |
| 1 | ShopModel |
| 2 | TransactionItemModel |
| 3 | TransactionModel |
| 4 | StockAdjustmentModel |
| 5 | DebtModel |
| 6 | DebtPaymentModel |
| 7 | PurchaseModel |
| 8 | PurchaseItemModel |
| 9 | ExpenseModel |
| 10 | StockMovementModel |
| 11 | SupplierModel |
| 12 | CashSessionModel |
| 13 | CashEntryModel |

Next available typeId: **14**

New fields on existing models: append a new `@HiveField(n, …)` (never renumber), nullable or with `defaultValue`, add it to `BackupCodec` encode/decode (bump `BackupCodec.version`, keep older versions readable) and document it in docs/DATA_MIGRATION.md.

Box `operation_journal` (untyped) holds in-flight multi-box operations; `main.dart` recovers it at start-up after `recoverInterruptedRestore()`, then runs `StockTrackingMigration` → `StockLedgerMigration` → `SupplierMigration` (also after a restore).

### After adding/changing Hive models
```bash
dart run build_runner build --delete-conflicting-outputs
```

### Validators
- Price (formatted money field) → validate `AppFormatters.parseMoney(v) > 0`; `AppValidators.price` only for plain-number fields
- Stock → `AppValidators.stockCount`  (rejects non-integer and negative)
- Required text → `AppValidators.required('message')`

### Service Locator (get_it)
- Blocs → `registerFactory`
- UseCases & Repositories → `registerLazySingleton`
- Root BlocProviders in `main.dart` consume the factory instance; never call `sl<XBloc>()` from within a page

### Routing (go_router)
All routes in `lib/config/routes/app_routes.dart`. Bottom-nav tabs use `StatefulShellRoute.indexedStack` (`app_shell.dart`); `activeTab` notifier lets the Kasir tab pause the camera.

Tabs:
- `/` → HomePage (Kasir: scanner + cart)
- `/products` → ProductListPage (`?filter=low` = low-stock filter)
- `/report` → SalesReportPage
- `/kasbon` → DebtListPage
- `/more` → MorePage (Lainnya: shop, printer, stock opname, backup)

Full-screen (root navigator, no bottom bar):
- `/checkout` → CheckoutPage (shows ReceiptSuccessView after payment)
- `/transaction` → TransactionDetailPage (requires `extra: Transaction`)
- `/products/add` → ProductFormPage (optional `extra: String` barcode)
- `/products/edit/:id` → ProductFormPage (requires `extra: Product`)
- `/kasbon/customer?name=…` → DebtCustomerPage
- `/scanner` → ScannerPage (pops with scanned value; product barcodes only, `?mode=qris` reads only QR for the shop's QRIS)
- `/purchases`, `/purchases/new` → PurchaseListPage / PurchaseFormPage
- `/expenses` → ExpensePage
- `/stock-opname`, `/shop`, `/printer`
- `/products/history` (extra Product), `/products/import`, `/restock`
- `/suppliers`, `/suppliers/detail` (extra supplier id), `/cash`, `/cash/session` (extra session id)

### After journaled operations
TransactionBloc only loads. After a successful sale/void/purchase the page reloads `ProductBloc`, `TransactionBloc` and (kasbon) `DebtBloc`. `CheckoutBloc` and `VoidSaleBloc` are provided per route in `app_routes.dart`.

### Release signing
Release builds are signed with `~/.donkap-keys/donkap-pos-release.jks` via `android/key.properties` (both gitignored; `DONKAP_KEY_PROPERTIES` may point elsewhere). Losing the keystore means future APKs cannot update installed apps — keep a backup. A release build **fails** without complete signing; `DONKAP_ALLOW_DEBUG_SIGNED_RELEASE=1` exists only for local, never-distributed tests. Checklist: docs/RELEASE_CHECKLIST.md

## Build & Deploy
```bash
# Tests (unit, integration, and layout at 320/360/390/412dp + 130% text)
flutter test

# Save screenshots of every main screen for review
RENDER_SCREENS=build/screens flutter test test/screens

# Generate Hive adapters (run after model changes)
dart run build_runner build --delete-conflicting-outputs

# Debug build
flutter build apk --debug

# Release build
flutter build apk --release

# Install to connected Android device
flutter install -d <device-id> --release

# List connected devices
flutter devices

# Android 6 device (e.g. Galaxy J2 Prime, 32-bit ARM): build ARM only, install via adb
flutter build apk --release --target-platform android-arm
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

### Android 6 (API 23) support
Flutter 3.35+ defaults to minSdk 24; this project forces 23 because the shop device runs Android 6.
- `android/app/build.gradle.kts`: `minSdk = "23".toInt()` — do NOT simplify to `minSdk = 23`; Flutter's migrator rewrites a plain literal below 24 back to `flutter.minSdkVersion` on build
- `android/build.gradle.kts`: `subprojects { afterEvaluate { ... minSdk = 23 } }` forces every plugin down to 23
- `flutter install` refuses API 23 devices — use `adb install -r`
- Not officially supported by Flutter: after upgrading Flutter or adding a plugin, re-test on an Android 6 device (scanner, Bluetooth printer, checkout). If it breaks, fallback is pinning Flutter 3.32 (last version supporting API 21–23)

## Dependencies (key)
- State: `flutter_bloc`
- DI: `get_it`
- DB: `hive`, `hive_flutter`
- Router: `go_router`
- Scanner: `mobile_scanner`
- Printer: `print_bluetooth_thermal`
- Haptic: `vibration`
- QR display: `pretty_qr_code`
- Formatting: `intl`
- IDs: `uuid`
