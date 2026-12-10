# Transaction integrity

## Problem

Hive has no transaction spanning several boxes. A sale touches `transactions`,
`products` (stock), `debts` (kasbon) and `settings` (invoice counter). Sequential
writes are **not atomic**: the process can die between any two of them.

## Options considered

| Option | Pros | Cons |
|---|---|---|
| Keep sequential writes, await each | Simple | Crash between writes leaves sale without stock change (or the reverse) |
| One box holding everything per sale | Single write | Requires rewriting every model and query; breaks existing data layout |
| Replace Hive with SQLite (drift/sqflite) | Real ACID transactions | Database replacement = major migration of merchant data; needs approval; not justified for Phase 1 |
| **Redo journal (chosen)** | Works with existing boxes and models; crash-safe; idempotent; testable | One extra write per operation; durability on power loss depends on the OS flushing the file |

## Design (`lib/core/data/operation_journal.dart`)

1. Validate against **persisted** data (not the cart snapshot).
2. Compute every final value: the full transaction record, **absolute** stock per
   product (never a delta), the kasbon record, the new invoice counter.
3. Store all of it as **one** record in box `operation_journal`, keyed by the
   operation id. A torn write of this record is discarded by Hive on open, so the
   operation simply did not happen.
4. Apply each write to its box, then delete the journal record.
5. On start-up (`main.dart`), `recover()` re-applies any remaining record. Because
   each write is an absolute `put`, applying a record twice gives the same result.
6. Every operation first finishes pending records (`applyPending`) and runs through a
   single serial queue (`run`), so validation and writes never interleave.

Operation ids are stable per screen: the checkout page creates one id; a retry after a
failure re-submits the same id. If the transaction already exists, the stored sale is
returned and nothing is applied again (duplicate-submission protection, together with
the disabled button while submitting).

### Covered operations

| Operation | Repository | Journal key |
|---|---|---|
| Sale (+ stock, kasbon, invoice no.) | `CheckoutRepositoryImpl.commitSale` | transaction id |
| Cancel sale (+ stock back, kasbon closed) | `VoidSaleRepositoryImpl.voidSale` | `void-<tx id>` |
| Purchase (+ stock, harga modal) | `PurchaseRepositoryImpl.commitPurchase` | `purchase-<id>` |

The UI clears the cart and shows "Transaksi berhasil" only after `commitSale` returns
success. On failure the cart stays and the error is shown.

## Void rules

- A voided sale cannot be voided again (checked on the persisted record).
- Stock is returned only where the sale deducted it (`TransactionItem.stockDeducted`).
  Legacy sales (field missing) are treated as deducted when the product is tracked now.
- The kasbon of the sale is **closed** (`Debt.cancelledAt`), never deleted; payments stay.
- `refundAmount` is stored on the transaction: the full total for paid sales, the amount
  already repaid for kasbon. The cashier is told to hand that money back.

## Restore safety (`BackupService.restoreFromJson`)

1. Parse and validate the whole file (`BackupCodec.decode`): structure, version,
   required fields, types, money (finite, ≥ 0, ≤ 10¹²), quantities, duplicate ids.
   All problems are collected; nothing is written if any exist.
2. Finish pending journal operations; run inside the same serial queue as sales.
3. Write a safety copy of the current data to
   `<app documents>/restore_safety/sebelum_pulihkan_<time>.json` and read it back
   to verify it. The last 5 copies are kept.
4. Set `restore_in_progress` → replace all boxes → clear the flag.
5. Write error: the safety copy is restored. Crash mid-restore: on next start
   `recoverInterruptedRestore()` restores the safety copy.

Backup files are **not encrypted** (the UI says so). They contain customer names,
phone numbers and kasbon. Encryption with a user passphrase and a checksum is a
candidate for Phase 2; it needs a decision on passphrase recovery (a forgotten
passphrase makes the backup useless).

## Durability limits (honest)

- Process kill (task killer, crash, battery pull of the app) is covered.
- Sudden power loss can lose writes still in the OS cache; the journal record may
  then be missing (operation not done) — not half-done.
- Stock opname, manual "Tambah stok", kasbon payments and expenses are single-box
  writes and are not journaled yet.
