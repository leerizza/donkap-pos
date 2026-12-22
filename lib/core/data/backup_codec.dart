import 'dart:convert';

import '../../features/debt/data/models/debt_model.dart';
import '../../features/expense/data/models/expense_model.dart';
import '../../features/inventory/data/models/stock_movement_model.dart';
import '../../features/supplier/data/models/supplier_model.dart';
import '../../features/cash/data/models/cash_session_model.dart';
import '../../features/product/data/models/product_model.dart';
import '../../features/product/domain/entities/product.dart';
import '../../features/purchase/data/models/purchase_model.dart';
import '../../features/shop/data/models/shop_model.dart';
import '../../features/stock_opname/data/models/stock_adjustment_model.dart';
import '../../features/transaction/data/models/transaction_item_model.dart';
import '../../features/transaction/data/models/transaction_model.dart';

/// The backup file could not be used; [problems] are shown to the user.
class BackupFormatException implements Exception {
  final List<String> problems;
  BackupFormatException(this.problems);

  String get message {
    final shown = problems.take(3).join('\n');
    final more =
        problems.length > 3 ? '\n…dan ${problems.length - 3} lainnya' : '';
    return 'File backup tidak bisa dipakai:\n$shown$more';
  }

  @override
  String toString() => message;
}

/// Every record of one backup, fully parsed and validated.
class BackupData {
  final List<ProductModel> products;
  final ShopModel? shop;
  final List<TransactionModel> transactions;
  final List<DebtModel> debts;
  final List<StockAdjustmentModel> adjustments;
  final List<PurchaseModel> purchases;
  final List<ExpenseModel> expenses;
  final List<StockMovementModel> movements;
  final List<SupplierModel> suppliers;
  final List<CashSessionModel> cashSessions;
  final int? invoiceCounter;

  const BackupData({
    this.products = const [],
    this.shop,
    this.transactions = const [],
    this.debts = const [],
    this.adjustments = const [],
    this.purchases = const [],
    this.expenses = const [],
    this.movements = const [],
    this.suppliers = const [],
    this.cashSessions = const [],
    this.invoiceCounter,
  });
}

/// Converts between [BackupData] and the JSON backup file.
///
/// Version history: 1 products/shop/transactions · 2 + kasbon, opname,
/// discount, void · 3 + purchases, expenses, grosir · 4 + stock tracking,
/// refund, kasbon cancellation · 5 + stock movement ledger, suppliers,
/// purchase supplierId, cash sessions, expense cashSessionId · 6 + products
/// sold by weight (soldByWeight, quickButton) and priceBasis on sale and
/// purchase items. Older versions stay readable (no ledger: the opening
/// balance is created after restore; missing new fields take their
/// defaults).
class BackupCodec {
  static const int version = 6;

  static Map<String, dynamic> encode(BackupData d) => {
        'version': version,
        'exportedAt': DateTime.now().toIso8601String(),
        'products': [
          for (final p in d.products)
            {
              'id': p.id,
              'name': p.name,
              'barcode': p.barcode,
              'price': p.price,
              'stock': p.stock,
              'category': p.category,
              'costPrice': p.costPrice,
              'wholesaleMinQty': p.wholesaleMinQty,
              'wholesalePrice': p.wholesalePrice,
              'packName': p.packName,
              'packSize': p.packSize,
              'unit': p.unit,
              'units': p.unitsRaw,
              'trackStock': p.trackStockRaw,
              'soldByWeight': p.soldByWeight,
              'quickButton': p.quickButton,
            }
        ],
        'shop': d.shop == null
            ? null
            : {
                'name': d.shop!.name,
                'addressLine1': d.shop!.addressLine1,
                'addressLine2': d.shop!.addressLine2,
                'phoneNumber': d.shop!.phoneNumber,
                'upiId': d.shop!.upiId,
                'footerText': d.shop!.footerText,
              },
        'transactions': [
          for (final tx in d.transactions)
            {
              'id': tx.id,
              'createdAtMs': tx.createdAtMs,
              'totalAmount': tx.totalAmount,
              'invoiceNumber': tx.invoiceNumberRaw,
              'paymentMethod': tx.paymentMethodRaw,
              'cashReceived': tx.cashReceivedRaw,
              'discountAmount': tx.discountAmountRaw,
              'voidedAtMs': tx.voidedAtMs,
              'voidReason': tx.voidReasonRaw,
              'customerName': tx.customerNameRaw,
              'refundAmount': tx.refundAmountRaw,
              'items': [
                for (final i in tx.itemModels)
                  {
                    'productId': i.productId,
                    'productName': i.productName,
                    'price': i.price,
                    'quantity': i.quantity,
                    'total': i.total,
                    'costPrice': i.costPrice,
                    'stockDeducted': i.stockDeducted,
                    'priceBasis': i.priceBasis,
                  }
              ],
            }
        ],
        'debts': [
          for (final debt in d.debts)
            {
              'id': debt.id,
              'customerName': debt.customerName,
              'phone': debt.phone,
              'amount': debt.amount,
              'note': debt.note,
              'createdAtMs': debt.createdAtMs,
              'transactionId': debt.transactionId,
              'cancelledAtMs': debt.cancelledAtMs,
              'payments': [
                for (final p in debt.paymentModels)
                  {
                    'id': p.id,
                    'amount': p.amount,
                    'paidAtMs': p.paidAtMs,
                    'note': p.note,
                  }
              ],
            }
        ],
        'stockAdjustments': [
          for (final a in d.adjustments)
            {
              'id': a.id,
              'productId': a.productId,
              'productName': a.productName,
              'previousStock': a.previousStock,
              'newStock': a.newStock,
              'reason': a.reasonRaw,
              'note': a.note,
              'createdAtMs': a.createdAtMs,
            }
        ],
        'purchases': [
          for (final p in d.purchases)
            {
              'id': p.id,
              'supplier': p.supplier,
              'supplierId': p.supplierId,
              'createdAtMs': p.createdAtMs,
              'note': p.note,
              'items': [
                for (final i in p.itemModels)
                  {
                    'productId': i.productId,
                    'productName': i.productName,
                    'quantity': i.quantity,
                    'unitCost': i.unitCost,
                    'priceBasis': i.priceBasis,
                  }
              ],
            }
        ],
        'expenses': [
          for (final e in d.expenses)
            {
              'id': e.id,
              'category': e.category,
              'amount': e.amount,
              'note': e.note,
              'dateMs': e.dateMs,
              'cashSessionId': e.cashSessionId,
            }
        ],
        'cashSessions': [
          for (final c in d.cashSessions)
            {
              'id': c.id,
              'openedAtMs': c.openedAtMs,
              'openingBalance': c.openingBalance,
              'entries': [
                for (final e in c.entryModels)
                  {
                    'id': e.id,
                    'isIn': e.isIn,
                    'amount': e.amount,
                    'note': e.note,
                    'atMs': e.atMs,
                  }
              ],
              'closedAtMs': c.closedAtMs,
              'countedCash': c.countedCash,
              'closingNote': c.closingNote,
              'summary': c.summaryRaw,
            }
        ],
        'suppliers': [
          for (final s in d.suppliers)
            {
              'id': s.id,
              'name': s.name,
              'phone': s.phone,
              'address': s.address,
              'note': s.note,
              'active': s.active,
              'createdAtMs': s.createdAtMs,
            }
        ],
        'stockMovements': [
          for (final m in d.movements)
            {
              'id': m.id,
              'productId': m.productId,
              'productName': m.productName,
              'type': m.typeRaw,
              'delta': m.delta,
              'previousStock': m.previousStock,
              'resultingStock': m.resultingStock,
              'referenceId': m.referenceId,
              'createdAtMs': m.createdAtMs,
              'reason': m.reason,
              'unitCost': m.unitCost,
            }
        ],
        'invoiceCounter': d.invoiceCounter,
      };

  /// Parses and validates the whole file; throws [BackupFormatException]
  /// listing every problem found. Nothing is written by this method.
  static BackupData decode(String json) {
    final Object? root;
    try {
      root = jsonDecode(json);
    } on FormatException {
      throw BackupFormatException(
          ['Isi file bukan JSON yang utuh (mungkin terpotong).']);
    }
    if (root is! Map<String, dynamic>) {
      throw BackupFormatException(['Struktur file tidak dikenali.']);
    }
    final v = root['version'];
    if (v is! int || v < 1 || v > version) {
      throw BackupFormatException([
        v is int && v > version
            ? 'Backup dibuat oleh versi aplikasi yang lebih baru. Perbarui aplikasi dulu.'
            : 'Versi backup tidak dikenali.'
      ]);
    }
    final r = _Reader();
    final data = BackupData(
      products: r.list(root, 'products', 'Produk', required: true, (m, at) {
        final stock = r.integer(m, 'stock', at, min: null);
        if (stock != null && stock < 0)
          r.problems.add('$at: stok minus ($stock).');
        return ProductModel(
          id: r.id(m, at, r.productIds),
          name: r.text(m, 'name', at, required: true),
          barcode: r.text(m, 'barcode', at),
          price: r.money(m, 'price', at, required: true),
          stock: stock ?? 0,
          category: r.text(m, 'category', at),
          costPrice: r.money(m, 'costPrice', at),
          wholesaleMinQty: r.integer(m, 'wholesaleMinQty', at) ?? 0,
          wholesalePrice: r.money(m, 'wholesalePrice', at),
          packName: r.text(m, 'packName', at),
          packSize: r.integer(m, 'packSize', at) ?? 0,
          unit: r.text(m, 'unit', at),
          unitsRaw: m['units'] is List
              ? [
                  for (final u in m['units'] as List)
                    if (u is Map) ProductUnit.fromMap(u).toMap()
                ]
              : null,
          trackStockRaw: r.boolean(m, 'trackStock', at),
          soldByWeight: r.boolean(m, 'soldByWeight', at) ?? false,
          quickButton: r.boolean(m, 'quickButton', at) ?? false,
        );
      }),
      shop: root['shop'] == null
          ? null
          : r.object(
              root['shop'],
              'Info toko',
              (m, at) => ShopModel(
                    name: r.text(m, 'name', at),
                    addressLine1: r.text(m, 'addressLine1', at),
                    addressLine2: r.text(m, 'addressLine2', at),
                    phoneNumber: r.text(m, 'phoneNumber', at),
                    upiId: r.text(m, 'upiId', at),
                    footerText: r.text(m, 'footerText', at),
                  )),
      transactions:
          r.list(root, 'transactions', 'Transaksi', required: true, (m, at) {
        final items = r.list(
            m,
            'items',
            '$at, barang',
            required: true,
            (i, iat) => TransactionItemModel(
                  productId: r.text(i, 'productId', iat, required: true),
                  productName: r.text(i, 'productName', iat),
                  price: r.money(i, 'price', iat),
                  quantity: r.integer(i, 'quantity', iat, min: 1) ?? 1,
                  total: r.money(i, 'total', iat),
                  costPrice: r.money(i, 'costPrice', iat),
                  stockDeducted: r.boolean(i, 'stockDeducted', iat),
                  priceBasis: r.priceBasis(i, iat),
                ));
        return TransactionModel(
          id: r.id(m, at, r.transactionIds),
          createdAtMs: r.timestamp(m, 'createdAtMs', at, required: true)!,
          itemModels: items,
          totalAmount: r.money(m, 'totalAmount', at, required: true),
          invoiceNumberRaw: r.optText(m, 'invoiceNumber', at),
          paymentMethodRaw: r.optText(m, 'paymentMethod', at),
          cashReceivedRaw: r.optMoney(m, 'cashReceived', at),
          discountAmountRaw: r.optMoney(m, 'discountAmount', at),
          voidedAtMs: r.timestamp(m, 'voidedAtMs', at),
          voidReasonRaw: r.optText(m, 'voidReason', at),
          customerNameRaw: r.optText(m, 'customerName', at),
          refundAmountRaw: r.optMoney(m, 'refundAmount', at),
        );
      }),
      debts: r.list(
          root,
          'debts',
          'Kasbon',
          (m, at) => DebtModel(
                id: r.id(m, at, r.debtIds),
                customerName: r.text(m, 'customerName', at, required: true),
                phone: r.text(m, 'phone', at),
                amount: r.money(m, 'amount', at, required: true),
                note: r.text(m, 'note', at),
                createdAtMs: r.timestamp(m, 'createdAtMs', at, required: true)!,
                transactionId: r.text(m, 'transactionId', at),
                cancelledAtMs: r.timestamp(m, 'cancelledAtMs', at),
                paymentModels: r.list(
                    m,
                    'payments',
                    '$at, pembayaran',
                    (p, pat) => DebtPaymentModel(
                          id: r.text(p, 'id', pat, required: true),
                          amount: r.money(p, 'amount', pat, required: true),
                          paidAtMs:
                              r.timestamp(p, 'paidAtMs', pat, required: true)!,
                          note: r.text(p, 'note', pat),
                        )),
              )),
      adjustments: r.list(
          root,
          'stockAdjustments',
          'Stock opname',
          (m, at) => StockAdjustmentModel(
                id: r.id(m, at, r.adjustmentIds),
                productId: r.text(m, 'productId', at, required: true),
                productName: r.text(m, 'productName', at),
                previousStock:
                    r.integer(m, 'previousStock', at, min: null) ?? 0,
                newStock: r.integer(m, 'newStock', at) ?? 0,
                reasonRaw: r.optText(m, 'reason', at) ?? 'other',
                note: r.text(m, 'note', at),
                createdAtMs: r.timestamp(m, 'createdAtMs', at, required: true)!,
              )),
      purchases: r.list(
          root,
          'purchases',
          'Barang masuk',
          (m, at) => PurchaseModel(
                id: r.id(m, at, r.purchaseIds),
                supplier: r.text(m, 'supplier', at),
                supplierId: r.text(m, 'supplierId', at),
                createdAtMs: r.timestamp(m, 'createdAtMs', at, required: true)!,
                note: r.text(m, 'note', at),
                itemModels: r.list(
                    m,
                    'items',
                    '$at, barang',
                    required: true,
                    (i, iat) => PurchaseItemModel(
                          productId:
                              r.text(i, 'productId', iat, required: true),
                          productName: r.text(i, 'productName', iat),
                          quantity: r.integer(i, 'quantity', iat, min: 1) ?? 1,
                          unitCost: r.money(i, 'unitCost', iat),
                          priceBasis: r.priceBasis(i, iat),
                        )),
              )),
      expenses: r.list(
          root,
          'expenses',
          'Pengeluaran',
          (m, at) => ExpenseModel(
                id: r.id(m, at, r.expenseIds),
                category: r.text(m, 'category', at, required: true),
                amount: r.money(m, 'amount', at, required: true),
                note: r.text(m, 'note', at),
                dateMs: r.timestamp(m, 'dateMs', at, required: true)!,
                cashSessionId: r.text(m, 'cashSessionId', at),
              )),
      cashSessions: r.list(
          root,
          'cashSessions',
          'Kas harian',
          (m, at) => CashSessionModel(
                id: r.id(m, at, r.cashSessionIds),
                openedAtMs: r.timestamp(m, 'openedAtMs', at, required: true)!,
                openingBalance: r.money(m, 'openingBalance', at),
                entryModels: r.list(
                    m,
                    'entries',
                    '$at, kas',
                    (e, eat) => CashEntryModel(
                          id: r.text(e, 'id', eat, required: true),
                          isIn: e['isIn'] == true,
                          amount: r.money(e, 'amount', eat, required: true),
                          note: r.text(e, 'note', eat),
                          atMs: r.timestamp(e, 'atMs', eat, required: true)!,
                        )),
                closedAtMs: r.timestamp(m, 'closedAtMs', at),
                countedCash: r.optMoney(m, 'countedCash', at),
                closingNote: r.text(m, 'closingNote', at),
                summaryRaw: m['summary'] is Map ? m['summary'] as Map : null,
              )),
      suppliers: r.list(
          root,
          'suppliers',
          'Supplier',
          (m, at) => SupplierModel(
                id: r.id(m, at, r.supplierIds),
                name: r.text(m, 'name', at, required: true),
                phone: r.text(m, 'phone', at),
                address: r.text(m, 'address', at),
                note: r.text(m, 'note', at),
                active: m['active'] is bool ? m['active'] as bool : true,
                createdAtMs: r.timestamp(m, 'createdAtMs', at, required: true)!,
              )),
      movements: r.list(
          root,
          'stockMovements',
          'Riwayat stok',
          (m, at) => StockMovementModel(
                id: r.id(m, at, r.movementIds),
                productId: r.text(m, 'productId', at, required: true),
                productName: r.text(m, 'productName', at),
                typeRaw: r.text(m, 'type', at, required: true),
                delta: r.integer(m, 'delta', at, min: null) ?? 0,
                previousStock:
                    r.integer(m, 'previousStock', at, min: null) ?? 0,
                resultingStock:
                    r.integer(m, 'resultingStock', at, min: null) ?? 0,
                referenceId: r.text(m, 'referenceId', at),
                createdAtMs: r.timestamp(m, 'createdAtMs', at, required: true)!,
                reason: r.text(m, 'reason', at),
                unitCost: r.money(m, 'unitCost', at),
              )),
      invoiceCounter:
          root['invoiceCounter'] is int ? root['invoiceCounter'] as int : null,
    );
    if (r.problems.isNotEmpty) throw BackupFormatException(r.problems);
    return data;
  }
}

/// Collects validation problems instead of failing on the first one.
/// Readers return a harmless placeholder on error; [problems] decides.
class _Reader {
  final problems = <String>[];
  final productIds = <String>{};
  final transactionIds = <String>{};
  final debtIds = <String>{};
  final adjustmentIds = <String>{};
  final purchaseIds = <String>{};
  final expenseIds = <String>{};
  final movementIds = <String>{};
  final supplierIds = <String>{};
  final cashSessionIds = <String>{};

  static const _maxMoney = 1e12;

  List<T> list<T>(Map<String, dynamic> m, String key, String label,
      T Function(Map<String, dynamic> m, String at) read,
      {bool required = false}) {
    final raw = m[key];
    if (raw == null) {
      if (required) problems.add('$label: data tidak ada.');
      return [];
    }
    if (raw is! List) {
      problems.add('$label: format tidak valid.');
      return [];
    }
    final out = <T>[];
    for (var i = 0; i < raw.length; i++) {
      final item = object(raw[i], '$label #${i + 1}', read);
      if (item != null) out.add(item);
    }
    return out;
  }

  T? object<T>(Object? raw, String at,
      T Function(Map<String, dynamic> m, String at) read) {
    if (raw is! Map<String, dynamic>) {
      problems.add('$at: format tidak valid.');
      return null;
    }
    return read(raw, at);
  }

  String id(Map<String, dynamic> m, String at, Set<String> seen) {
    final v = text(m, 'id', at, required: true);
    if (v.isNotEmpty && !seen.add(v)) problems.add('$at: id ganda ($v).');
    return v;
  }

  String text(Map<String, dynamic> m, String key, String at,
      {bool required = false}) {
    final v = m[key];
    if (v == null) {
      if (required) problems.add('$at: "$key" kosong.');
      return '';
    }
    if (v is! String) {
      problems.add('$at: "$key" harus teks.');
      return '';
    }
    if (required && v.trim().isEmpty) problems.add('$at: "$key" kosong.');
    return v;
  }

  String? optText(Map<String, dynamic> m, String key, String at) =>
      m[key] == null ? null : text(m, key, at);

  double money(Map<String, dynamic> m, String key, String at,
      {bool required = false}) {
    final v = m[key];
    if (v == null) {
      if (required) problems.add('$at: "$key" kosong.');
      return 0;
    }
    if (v is! num || !v.isFinite || v < 0 || v > _maxMoney) {
      problems.add('$at: nilai uang "$key" tidak valid ($v).');
      return 0;
    }
    return v.toDouble();
  }

  double? optMoney(Map<String, dynamic> m, String key, String at) =>
      m[key] == null ? null : money(m, key, at);

  /// [min] null allows any integer; callers report negatives themselves.
  int? integer(Map<String, dynamic> m, String key, String at, {int? min = 0}) {
    final v = m[key];
    if (v == null) return null;
    if (v is! int) {
      problems.add('$at: "$key" harus bilangan bulat ($v).');
      return null;
    }
    if (min != null && v < min) {
      problems.add('$at: "$key" tidak boleh kurang dari $min ($v).');
      return null;
    }
    return v;
  }

  int? timestamp(Map<String, dynamic> m, String key, String at,
      {bool required = false}) {
    final v = m[key];
    if (v == null) {
      if (required) {
        problems.add('$at: tanggal "$key" kosong.');
        return 0;
      }
      return null;
    }
    if (v is! int || v < 0) {
      problems.add('$at: tanggal "$key" tidak valid.');
      return 0;
    }
    return v;
  }

  /// 1, or 1000 for a line sold by weight; missing in older backups.
  int priceBasis(Map<String, dynamic> m, String at) {
    final v = m['priceBasis'];
    if (v == null) return 1;
    if (v == 1 || v == 1000) return v as int;
    problems.add('$at: basis harga tidak dikenal ($v).');
    return 1;
  }

  bool? boolean(Map<String, dynamic> m, String key, String at) {
    final v = m[key];
    if (v == null || v is bool) return v as bool?;
    problems.add('$at: "$key" harus true/false.');
    return null;
  }
}
