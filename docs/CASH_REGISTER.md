# Kas harian (cash register)

Box `cash_sessions` (`CashSessionModel` typeId 12 with `CashEntryModel` typeId 13).
One record per shift; every change rewrites that one record, so no journal is needed.

1. **Buka kasir**: counted float (saldo awal). Only one open shift at a time.
2. During the shift: **Kas masuk / Kas keluar** for money added or taken by hand
   (uang kecil, setor bank). Expenses created while a shift is open have
   "Diambil dari uang laci kasir" (on by default); those link to the shift
   (`Expense.cashSessionId`).
3. **Tutup kasir**: the owner counts the drawer; the app shows

   saldo seharusnya = saldo awal + penjualan tunai + pembayaran kasbon + kas masuk
   − pengembalian − kas keluar − pengeluaran tunai

   and selisih = aktual − seharusnya. The figures are frozen in the session at closing
   (`closedSummary`), so later edits cannot change a closed shift. The summary can be
   shared as text (WhatsApp etc.).

Rules (`CashSummary.compute`):
- only sales made between opening and closing;
- QRIS and transfer never count toward the drawer (shown for information);
- kasbon sales are not cash; kasbon repayments received in the shift are cash
  (payments have no method field yet);
- a cash or kasbon sale cancelled during the shift subtracts its `refundAmount`;
  cancelling a sale from an earlier shift reduces this shift's drawer;
- expenses count only when linked to the shift.

Not included: several cashiers/drawers at once, cash denominations count.
