# Donkap POS — CLAUDE.md

## Project Overview
Flutter offline-first POS (Point of Sale) app for small-medium retail shops.
Target platform: Android (primary, **min Android 6 / API 23**). iOS secondary.
Package name: `billing_app`

## Architecture
**Clean Architecture + Feature-First layout:**
```
lib/
├── core/              # Shared utilities, theme, DI, Hive init
│   ├── data/          # HiveDatabase (all box registrations here)
│   ├── error/         # Failure (abstract), CacheFailure
│   ├── theme/         # AppTheme
│   ├── usecase/       # UseCase<Result,Params> base + NoParams
│   ├── utils/         # AppValidators, PrinterHelper, AppFormatters
│   └── widgets/       # PrimaryButton, InputLabel
└── features/
    ├── billing/       # Cart, checkout, scanner — BillingBloc
    ├── product/       # CRUD inventory — ProductBloc
    ├── transaction/   # Saved receipts, sales report — TransactionBloc
    ├── shop/          # Shop info for receipts — ShopBloc
    └── settings/      # Bluetooth printer — PrinterBloc
```

Each feature: `domain/` (entities, repos, usecases) → `data/` (models, repo_impl) → `presentation/` (bloc, pages).

## Key Rules

### Code
- No comments unless the WHY is non-obvious
- No error handling for impossible scenarios
- No `stock < 0` — always clamp: `(stock - qty).clamp(0, maxInt)`
- Currency display: `NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0)` — never `toStringAsFixed(2)` for display
- Low-stock threshold: `AppConstants.lowStockThreshold` (= 5) — never hardcode the literal

### Hive TypeIds (DO NOT REUSE)
| typeId | Class |
|--------|-------|
| 0 | ProductModel |
| 1 | ShopModel |
| 2 | TransactionItemModel |
| 3 | TransactionModel |
| 4 | StockAdjustmentModel |

Next available typeId: **5**

### After adding/changing Hive models
```bash
dart run build_runner build --delete-conflicting-outputs
```

### Validators
- Price → `AppValidators.price`
- Stock → `AppValidators.stockCount`  (rejects non-integer and negative)
- Required text → `AppValidators.required('message')`

### Service Locator (get_it)
- Blocs → `registerFactory`
- UseCases & Repositories → `registerLazySingleton`
- Root BlocProviders in `main.dart` consume the factory instance; never call `sl<XBloc>()` from within a page

### Routing (go_router)
All routes in `lib/config/routes/app_routes.dart`. Current routes:
- `/` → HomePage (scanner + cart)
- `/checkout` → CheckoutPage
- `/scanner` → ScannerPage (shared between billing & products)
- `/products` → ProductListPage
- `/products/add` → AddProductPage
- `/products/edit/:id` → EditProductPage (requires `extra: Product`)
- `/shop` → ShopDetailsPage
- `/settings` → SettingsPage
- `/report` → SalesReportPage

### TransactionBloc save flow
After `SaveTransactionEvent` succeeds, bloc dispatches `LoadTransactionsEvent` to keep `TransactionLoaded` state alive for `SalesReportPage`.

## Build & Deploy
```bash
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
