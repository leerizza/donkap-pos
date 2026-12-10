# Design system

Donkap POS is a work tool used at a shop counter, often on a small, old Android
phone (Galaxy J2 Prime, 360×640dp, Android 6). Screens show content and actions,
not decoration.

## Identity (do not change)
- Primary color `AppColors.primary` `#0F8A7E`, darker `primaryDark` for text on soft backgrounds.
- Font: Plus Jakarta Sans, bundled in `assets/fonts` (no network fonts).
- Five tabs: Kasir (default) · Produk · Laporan · Kasbon · Lainnya. No dashboard screen.

## Tokens (`lib/core/theme/app_theme.dart`)
| Token | Value | Use |
|---|---|---|
| `AppRadius.sm` | 6 | badges, steppers, small controls |
| `AppRadius.md` | 8 | buttons, inputs, chips, banners, camera preview |
| `AppRadius.lg` | 12 | cards (`AppCard`) |
| Bottom sheet top corners | 24 | sheets only |

Change rounding only through these tokens. No `BorderRadius.circular(999)` pills.

Colors: only `AppColors.*`. Tone colors (success/warning/danger/info) carry meaning
(stock state, kasbon owed, loss) and are not used for decoration.

The theme `TextTheme` is applied with `fontFamily` (see `AppTheme.lightTheme`);
without it body text silently falls back to the system font.

## Components (`lib/core/widgets/app_widgets.dart`)
- `AppCard`: white, 1px border, `AppRadius.lg`, no shadow. Never put a card inside a card.
- `IconBox`: a tinted icon at a fixed size, without a background box.
- `MenuTile` / `MenuGroup`: grouped settings rows with a plain icon.
- `InfoBanner`: one-line notice with an optional action and close button (has a tooltip).
- `QtyStepper`: 44×44dp minus and plus targets, with semantic labels.
- `BottomActionBar`: sticky primary action above the system inset.
- `EmptyState`: icon, title and one sentence; no illustration.
- `KeyValueRow`: label and amount lines in summaries.

## Layout rules
- Lists are flat rows separated by dividers (Kasir cart, Produk), not one card per row.
- Amounts are right-aligned, bold and never split: use `FittedBox(scaleDown)` for big
  totals, and a non-breaking space where an amount sits inside wrapping text.
- Primary action of a screen lives in `BottomActionBar` (Bayar, Selesaikan Pembayaran).
- Touch targets at least 48dp; icon-only buttons need a `tooltip` (it is also the
  screen-reader label).
- FABs on tab pages use `heroTag: null` (several tabs are alive at once).

## Not allowed
Gradients, glassmorphism, decorative illustrations, emoji as icons, nested cards,
pastel tiles for decoration, heavy shadows, decorative badges, bento grids, big
greetings, filler subtitles, animations without a purpose, invented analytics,
marketing copy, hero sections.

## Wording
Bahasa Indonesia, plain and short (KBBI/EYD V). Fixed terms:
- **Kasbon** (never hutang/utang/bon).
- **Penjualan** = revenue; **Kas masuk** = money actually received.
- **Laba kotor**, **Pengeluaran**, **Estimasi laba operasional**. Use the prefix "Perkiraan"
  when some sold items have no harga modal.
- **Barang masuk** for purchases from suppliers (stock, not an expense).
- QRIS and transfer are **dicatat manual**: the app does not verify payments.

## Verification
`test/screens/render_screens_test.dart` opens every main screen at 320, 360, 390
and 412dp, and at 360dp with 130% text. Any overflow fails `flutter test`. To save
screenshots for review:

```bash
RENDER_SCREENS=build/screens flutter test test/screens
```

Before/after screenshots of Phase 2 (360dp): `docs/screenshots/phase2/`.
