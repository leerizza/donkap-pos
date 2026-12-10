import 'package:hive_flutter/hive_flutter.dart';
import '../../features/product/data/models/product_model.dart';
import '../../features/shop/data/models/shop_model.dart';
import '../../features/transaction/data/models/transaction_item_model.dart';
import '../../features/transaction/data/models/transaction_model.dart';
import '../../features/stock_opname/data/models/stock_adjustment_model.dart';
import '../../features/debt/data/models/debt_model.dart';
import '../../features/expense/data/models/expense_model.dart';
import '../../features/purchase/data/models/purchase_model.dart';
import '../../features/inventory/data/models/stock_movement_model.dart';
import '../../features/supplier/data/models/supplier_model.dart';
import '../../features/cash/data/models/cash_session_model.dart';

class HiveDatabase {
  static const String productBoxName = 'products';
  static const String shopBoxName = 'shop';
  static const String settingsBoxName = 'settings';
  static const String transactionBoxName = 'transactions';
  static const String stockAdjustmentBoxName = 'stock_adjustments';
  static const String debtBoxName = 'debts';
  static const String purchaseBoxName = 'purchases';
  static const String expenseBoxName = 'expenses';
  static const String stockMovementBoxName = 'stock_movements';
  static const String supplierBoxName = 'suppliers';
  static const String cashSessionBoxName = 'cash_sessions';

  static const String journalBoxName = 'operation_journal';

  static Future<void> init() async {
    await Hive.initFlutter();
    registerAdapters();
    await openBoxes();
  }

  static void _register<T>(TypeAdapter<T> adapter) {
    if (!Hive.isAdapterRegistered(adapter.typeId))
      Hive.registerAdapter(adapter);
  }

  /// Safe to call more than once (tests re-initialise Hive per case).
  static void registerAdapters() {
    _register(ProductModelAdapter());
    _register(ShopModelAdapter());
    _register(TransactionItemModelAdapter());
    _register(TransactionModelAdapter());
    _register(StockAdjustmentModelAdapter());
    _register(DebtModelAdapter());
    _register(DebtPaymentModelAdapter());
    _register(PurchaseModelAdapter());
    _register(PurchaseItemModelAdapter());
    _register(ExpenseModelAdapter());
    _register(StockMovementModelAdapter());
    _register(SupplierModelAdapter());
    _register(CashEntryModelAdapter());
    _register(CashSessionModelAdapter());
  }

  static Future<void> openBoxes() async {
    await Hive.openBox<ProductModel>(productBoxName);
    await Hive.openBox<ShopModel>(shopBoxName);
    await Hive.openBox(settingsBoxName);
    await Hive.openBox<TransactionModel>(transactionBoxName);
    await Hive.openBox<StockAdjustmentModel>(stockAdjustmentBoxName);
    await Hive.openBox<DebtModel>(debtBoxName);
    await Hive.openBox<PurchaseModel>(purchaseBoxName);
    await Hive.openBox<ExpenseModel>(expenseBoxName);
    await Hive.openBox<StockMovementModel>(stockMovementBoxName);
    await Hive.openBox<SupplierModel>(supplierBoxName);
    await Hive.openBox<CashSessionModel>(cashSessionBoxName);
    await Hive.openBox(journalBoxName);
  }

  static Box<ProductModel> get productBox =>
      Hive.box<ProductModel>(productBoxName);
  static Box<ShopModel> get shopBox => Hive.box<ShopModel>(shopBoxName);
  static Box get settingsBox => Hive.box(settingsBoxName);
  static Box<TransactionModel> get transactionBox =>
      Hive.box<TransactionModel>(transactionBoxName);
  static Box<StockAdjustmentModel> get stockAdjustmentBox =>
      Hive.box<StockAdjustmentModel>(stockAdjustmentBoxName);
  static Box<DebtModel> get debtBox => Hive.box<DebtModel>(debtBoxName);
  static Box<PurchaseModel> get purchaseBox =>
      Hive.box<PurchaseModel>(purchaseBoxName);
  static Box<ExpenseModel> get expenseBox =>
      Hive.box<ExpenseModel>(expenseBoxName);
  static Box<StockMovementModel> get stockMovementBox =>
      Hive.box<StockMovementModel>(stockMovementBoxName);
  static Box<SupplierModel> get supplierBox =>
      Hive.box<SupplierModel>(supplierBoxName);
  static Box<CashSessionModel> get cashSessionBox =>
      Hive.box<CashSessionModel>(cashSessionBoxName);
  static Box get journalBox => Hive.box(journalBoxName);

  /// The open box called [name] with its stored type (Hive refuses an
  /// untyped lookup of a typed box). Used by the operation journal.
  static Box boxByName(String name) => switch (name) {
        productBoxName => productBox,
        shopBoxName => shopBox,
        settingsBoxName => settingsBox,
        transactionBoxName => transactionBox,
        stockAdjustmentBoxName => stockAdjustmentBox,
        debtBoxName => debtBox,
        purchaseBoxName => purchaseBox,
        expenseBoxName => expenseBox,
        stockMovementBoxName => stockMovementBox,
        supplierBoxName => supplierBox,
        cashSessionBoxName => cashSessionBox,
        _ => throw ArgumentError('Unknown box $name'),
      };
}
