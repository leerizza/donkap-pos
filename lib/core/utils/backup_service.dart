import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/hive_database.dart';
import '../../features/product/data/models/product_model.dart';
import '../../features/shop/data/models/shop_model.dart';
import '../../features/transaction/data/models/transaction_item_model.dart';
import '../../features/transaction/data/models/transaction_model.dart';
import '../../features/debt/data/models/debt_model.dart';
import '../../features/stock_opname/data/models/stock_adjustment_model.dart';
import '../../features/purchase/data/models/purchase_model.dart';
import '../../features/expense/data/models/expense_model.dart';

class BackupService {
  static const int _version = 3;
  static const String _shopKey = 'shop_details';
  static const String _lastBackupKey = 'last_backup_ms';
  static const int reminderDays = 7;

  static DateTime? get lastBackupAt {
    final ms = HiveDatabase.settingsBox.get(_lastBackupKey) as int?;
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// True when there is sales data that has not been backed up recently.
  static bool get isBackupDue {
    if (HiveDatabase.transactionBox.isEmpty) return false;
    final last = lastBackupAt;
    return last == null ||
        DateTime.now().difference(last).inDays >= reminderDays;
  }

  Future<void> exportBackup() async {
    final json = const JsonEncoder.withIndent('  ').convert(_collectData());
    final dir = await getTemporaryDirectory();
    final dateStr = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final file = File('${dir.path}/donkap_backup_$dateStr.json');
    await file.writeAsString(json);
    final result = await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/json')],
      subject: 'Donkap POS Backup $dateStr',
    );
    if (result.status != ShareResultStatus.dismissed) {
      await HiveDatabase.settingsBox
          .put(_lastBackupKey, DateTime.now().millisecondsSinceEpoch);
    }
  }

  /// Returns 'ok' on success, or an error message string.
  Future<String> importBackup() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result == null || result.files.single.path == null) return 'batal';

    try {
      final content = await File(result.files.single.path!).readAsString();
      final data = jsonDecode(content) as Map<String, dynamic>;
      final version = data['version'];
      if (version is! int || version < 1 || version > _version) {
        return 'Format backup tidak dikenal';
      }
      await _restoreData(data);
      return 'ok';
    } catch (_) {
      return 'File backup rusak atau tidak valid';
    }
  }

  Map<String, dynamic> _collectData() {
    final products = HiveDatabase.productBox.values
        .map((p) => {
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
            })
        .toList();

    final shopEntry = HiveDatabase.shopBox.get(_shopKey);
    final shop = shopEntry == null
        ? null
        : {
            'name': shopEntry.name,
            'addressLine1': shopEntry.addressLine1,
            'addressLine2': shopEntry.addressLine2,
            'phoneNumber': shopEntry.phoneNumber,
            'upiId': shopEntry.upiId,
            'footerText': shopEntry.footerText,
          };

    final transactions = HiveDatabase.transactionBox.values
        .map((tx) => {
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
              'items': tx.itemModels
                  .map((i) => {
                        'productId': i.productId,
                        'productName': i.productName,
                        'price': i.price,
                        'quantity': i.quantity,
                        'total': i.total,
                        'costPrice': i.costPrice,
                      })
                  .toList(),
            })
        .toList();

    final debts = HiveDatabase.debtBox.values
        .map((d) => {
              'id': d.id,
              'customerName': d.customerName,
              'phone': d.phone,
              'amount': d.amount,
              'note': d.note,
              'createdAtMs': d.createdAtMs,
              'transactionId': d.transactionId,
              'payments': d.paymentModels
                  .map((p) => {
                        'id': p.id,
                        'amount': p.amount,
                        'paidAtMs': p.paidAtMs,
                        'note': p.note,
                      })
                  .toList(),
            })
        .toList();

    final adjustments = HiveDatabase.stockAdjustmentBox.values
        .map((a) => {
              'id': a.id,
              'productId': a.productId,
              'productName': a.productName,
              'previousStock': a.previousStock,
              'newStock': a.newStock,
              'reason': a.reasonRaw,
              'note': a.note,
              'createdAtMs': a.createdAtMs,
            })
        .toList();

    final purchases = HiveDatabase.purchaseBox.values
        .map((p) => {
              'id': p.id,
              'supplier': p.supplier,
              'createdAtMs': p.createdAtMs,
              'note': p.note,
              'items': p.itemModels
                  .map((i) => {
                        'productId': i.productId,
                        'productName': i.productName,
                        'quantity': i.quantity,
                        'unitCost': i.unitCost,
                      })
                  .toList(),
            })
        .toList();

    final expenses = HiveDatabase.expenseBox.values
        .map((e) => {
              'id': e.id,
              'category': e.category,
              'amount': e.amount,
              'note': e.note,
              'dateMs': e.dateMs,
            })
        .toList();

    return {
      'version': _version,
      'exportedAt': DateTime.now().toIso8601String(),
      'products': products,
      'shop': shop,
      'transactions': transactions,
      'debts': debts,
      'stockAdjustments': adjustments,
      'purchases': purchases,
      'expenses': expenses,
      'invoiceCounter': HiveDatabase.settingsBox.get('invoice_counter'),
    };
  }

  static double _d(dynamic v) => v == null ? 0 : (v as num).toDouble();
  static double? _dn(dynamic v) => v == null ? null : (v as num).toDouble();

  Future<void> _restoreData(Map<String, dynamic> data) async {
    await HiveDatabase.productBox.clear();
    await HiveDatabase.shopBox.clear();
    await HiveDatabase.transactionBox.clear();
    await HiveDatabase.debtBox.clear();
    await HiveDatabase.stockAdjustmentBox.clear();
    await HiveDatabase.purchaseBox.clear();
    await HiveDatabase.expenseBox.clear();

    for (final p in (data['products'] as List).cast<Map<String, dynamic>>()) {
      final model = ProductModel(
        id: p['id'],
        name: p['name'],
        barcode: p['barcode'] ?? '',
        price: _d(p['price']),
        stock: p['stock'] as int,
        category: p['category'] ?? '',
        costPrice: _d(p['costPrice']),
        wholesaleMinQty: (p['wholesaleMinQty'] as int?) ?? 0,
        wholesalePrice: _d(p['wholesalePrice']),
        packName: p['packName'] ?? '',
        packSize: (p['packSize'] as int?) ?? 0,
      );
      await HiveDatabase.productBox.put(model.id, model);
    }

    if (data['shop'] != null) {
      final s = data['shop'] as Map<String, dynamic>;
      await HiveDatabase.shopBox.put(
        _shopKey,
        ShopModel(
          name: s['name'] ?? '',
          addressLine1: s['addressLine1'] ?? '',
          addressLine2: s['addressLine2'] ?? '',
          phoneNumber: s['phoneNumber'] ?? '',
          upiId: s['upiId'] ?? '',
          footerText: s['footerText'] ?? '',
        ),
      );
    }

    for (final tx
        in (data['transactions'] as List).cast<Map<String, dynamic>>()) {
      final items = (tx['items'] as List)
          .cast<Map<String, dynamic>>()
          .map((i) => TransactionItemModel(
                productId: i['productId'],
                productName: i['productName'],
                price: _d(i['price']),
                quantity: i['quantity'] as int,
                total: _d(i['total']),
                costPrice: _d(i['costPrice']),
              ))
          .toList();

      final model = TransactionModel(
        id: tx['id'],
        createdAtMs: tx['createdAtMs'] as int,
        itemModels: items,
        totalAmount: _d(tx['totalAmount']),
        invoiceNumberRaw: tx['invoiceNumber'] as String?,
        paymentMethodRaw: tx['paymentMethod'] as String?,
        cashReceivedRaw: _dn(tx['cashReceived']),
        discountAmountRaw: _dn(tx['discountAmount']),
        voidedAtMs: tx['voidedAtMs'] as int?,
        voidReasonRaw: tx['voidReason'] as String?,
        customerNameRaw: tx['customerName'] as String?,
      );
      await HiveDatabase.transactionBox.put(model.id, model);
    }

    for (final d in ((data['debts'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()) {
      final model = DebtModel(
        id: d['id'],
        customerName: d['customerName'],
        phone: d['phone'] ?? '',
        amount: _d(d['amount']),
        note: d['note'] ?? '',
        createdAtMs: d['createdAtMs'] as int,
        transactionId: d['transactionId'] ?? '',
        paymentModels: (d['payments'] as List)
            .cast<Map<String, dynamic>>()
            .map((p) => DebtPaymentModel(
                  id: p['id'],
                  amount: _d(p['amount']),
                  paidAtMs: p['paidAtMs'] as int,
                  note: p['note'] ?? '',
                ))
            .toList(),
      );
      await HiveDatabase.debtBox.put(model.id, model);
    }

    for (final a in ((data['stockAdjustments'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()) {
      final model = StockAdjustmentModel(
        id: a['id'],
        productId: a['productId'],
        productName: a['productName'],
        previousStock: a['previousStock'] as int,
        newStock: a['newStock'] as int,
        reasonRaw: a['reason'] ?? 'other',
        note: a['note'] ?? '',
        createdAtMs: a['createdAtMs'] as int,
      );
      await HiveDatabase.stockAdjustmentBox.put(model.id, model);
    }

    for (final p in ((data['purchases'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()) {
      final model = PurchaseModel(
        id: p['id'],
        supplier: p['supplier'] ?? '',
        createdAtMs: p['createdAtMs'] as int,
        note: p['note'] ?? '',
        itemModels: (p['items'] as List)
            .cast<Map<String, dynamic>>()
            .map((i) => PurchaseItemModel(
                  productId: i['productId'],
                  productName: i['productName'],
                  quantity: i['quantity'] as int,
                  unitCost: _d(i['unitCost']),
                ))
            .toList(),
      );
      await HiveDatabase.purchaseBox.put(model.id, model);
    }

    for (final e in ((data['expenses'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()) {
      final model = ExpenseModel(
        id: e['id'],
        category: e['category'],
        amount: _d(e['amount']),
        note: e['note'] ?? '',
        dateMs: e['dateMs'] as int,
      );
      await HiveDatabase.expenseBox.put(model.id, model);
    }

    final counter = data['invoiceCounter'];
    if (counter is int) {
      await HiveDatabase.settingsBox.put('invoice_counter', counter);
    }
  }
}
