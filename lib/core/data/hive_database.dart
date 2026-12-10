import 'package:hive_flutter/hive_flutter.dart';
import '../../features/product/data/models/product_model.dart';
import '../../features/shop/data/models/shop_model.dart';
import '../../features/transaction/data/models/transaction_item_model.dart';
import '../../features/transaction/data/models/transaction_model.dart';
import '../../features/stock_opname/data/models/stock_adjustment_model.dart';
import '../../features/debt/data/models/debt_model.dart';
import '../../features/expense/data/models/expense_model.dart';
import '../../features/purchase/data/models/purchase_model.dart';

class HiveDatabase {
  static const String productBoxName = 'products';
  static const String shopBoxName = 'shop';
  static const String settingsBoxName = 'settings';
  static const String transactionBoxName = 'transactions';
  static const String stockAdjustmentBoxName = 'stock_adjustments';
  static const String debtBoxName = 'debts';
  static const String purchaseBoxName = 'purchases';
  static const String expenseBoxName = 'expenses';

  static Future<void> init() async {
    await Hive.initFlutter();

    // Register Adapters
    Hive.registerAdapter(ProductModelAdapter());
    Hive.registerAdapter(ShopModelAdapter());
    Hive.registerAdapter(TransactionItemModelAdapter());
    Hive.registerAdapter(TransactionModelAdapter());
    Hive.registerAdapter(StockAdjustmentModelAdapter());
    Hive.registerAdapter(DebtModelAdapter());
    Hive.registerAdapter(DebtPaymentModelAdapter());
    Hive.registerAdapter(PurchaseModelAdapter());
    Hive.registerAdapter(PurchaseItemModelAdapter());
    Hive.registerAdapter(ExpenseModelAdapter());

    // Open Boxes
    await Hive.openBox<ProductModel>(productBoxName);
    await Hive.openBox<ShopModel>(shopBoxName);
    await Hive.openBox(settingsBoxName);
    await Hive.openBox<TransactionModel>(transactionBoxName);
    await Hive.openBox<StockAdjustmentModel>(stockAdjustmentBoxName);
    await Hive.openBox<DebtModel>(debtBoxName);
    await Hive.openBox<PurchaseModel>(purchaseBoxName);
    await Hive.openBox<ExpenseModel>(expenseBoxName);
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
}
