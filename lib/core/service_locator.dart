import 'package:get_it/get_it.dart';
import '../../features/cash/data/repositories/cash_repository.dart';
import '../../features/product/data/catalog/barcode_lookup.dart';
import '../../features/product/data/import/product_import_service.dart';
import '../../features/cash/presentation/bloc/cash_bloc.dart';
import '../../features/supplier/data/repositories/supplier_repository.dart';
import '../../features/supplier/presentation/bloc/supplier_bloc.dart';
import '../../features/product/data/repositories/product_repository_impl.dart';
import '../../features/product/domain/repositories/product_repository.dart';
import '../../features/product/domain/usecases/product_usecases.dart';
import '../../features/product/presentation/bloc/product_bloc.dart';
import '../../features/shop/data/repositories/shop_repository_impl.dart';
import '../../features/shop/domain/repositories/shop_repository.dart';
import '../../features/shop/domain/usecases/shop_usecases.dart';
import '../../features/shop/presentation/bloc/shop_bloc.dart';
import '../../features/settings/data/repositories/printer_repository_impl.dart';
import '../../features/settings/domain/repositories/printer_repository.dart';
import '../../features/settings/presentation/bloc/printer_bloc.dart';
import '../../features/transaction/data/repositories/transaction_repository_impl.dart';
import '../../features/transaction/domain/repositories/transaction_repository.dart';
import '../../features/transaction/domain/usecases/transaction_usecases.dart';
import '../../features/transaction/presentation/bloc/transaction_bloc.dart';
import '../../features/stock_opname/data/repositories/stock_adjustment_repository_impl.dart';
import '../../features/stock_opname/domain/repositories/stock_adjustment_repository.dart';
import '../../features/stock_opname/domain/usecases/stock_adjustment_usecases.dart';
import '../../features/stock_opname/presentation/bloc/stock_adjustment_bloc.dart';

import '../../features/debt/data/repositories/debt_repository_impl.dart';
import '../../features/debt/domain/repositories/debt_repository.dart';
import '../../features/debt/domain/usecases/debt_usecases.dart';
import '../../features/debt/presentation/bloc/debt_bloc.dart';

import '../../features/expense/data/repositories/expense_repository_impl.dart';
import '../../features/expense/domain/repositories/expense_repository.dart';
import '../../features/expense/domain/usecases/expense_usecases.dart';
import '../../features/expense/presentation/bloc/expense_bloc.dart';
import '../../features/purchase/data/repositories/purchase_repository_impl.dart';
import '../../features/purchase/domain/repositories/purchase_repository.dart';
import '../../features/purchase/domain/usecases/purchase_usecases.dart';
import '../../features/purchase/presentation/bloc/purchase_bloc.dart';

import '../../features/billing/data/repositories/checkout_repository_impl.dart';
import '../../features/billing/domain/repositories/checkout_repository.dart';
import '../../features/billing/domain/usecases/complete_checkout.dart';
import '../../features/billing/presentation/bloc/checkout_bloc.dart';
import '../../features/transaction/data/repositories/void_sale_repository_impl.dart';
import '../../features/transaction/domain/repositories/void_sale_repository.dart';
import '../../features/transaction/domain/usecases/void_sale.dart';
import '../../features/transaction/presentation/bloc/void_sale_bloc.dart';
import 'data/operation_journal.dart';
import 'utils/backup_service.dart';

final sl = GetIt.instance;

Future<void> init() async {
  // Features - Product
  // Bloc
  sl.registerFactory(
    () => ProductBloc(
      getProductsUseCase: sl(),
      addProductUseCase: sl(),
      updateProductUseCase: sl(),
      deleteProductUseCase: sl(),
    ),
  );

  sl.registerFactory(
    () => ShopBloc(
      getShopUseCase: sl(),
      updateShopUseCase: sl(),
    ),
  );

  sl.registerFactory(
    () => PrinterBloc(
      repository: sl(),
    ),
  );

  // Use cases
  sl.registerLazySingleton(() => GetProductsUseCase(sl()));
  sl.registerLazySingleton(() => AddProductUseCase(sl()));
  sl.registerLazySingleton(() => UpdateProductUseCase(sl()));
  sl.registerLazySingleton(() => DeleteProductUseCase(sl()));
  sl.registerLazySingleton(() => GetProductByBarcodeUseCase(sl()));

  // Repository
  sl.registerLazySingleton<ProductRepository>(
    () => ProductRepositoryImpl(sl()),
  );

  // Features - Shop
  // Use cases
  sl.registerLazySingleton(() => GetShopUseCase(sl()));
  sl.registerLazySingleton(() => UpdateShopUseCase(sl()));

  // Repository
  sl.registerLazySingleton<ShopRepository>(
    () => ShopRepositoryImpl(),
  );

  // Features - Settings / Printer
  sl.registerLazySingleton<PrinterRepository>(
    () => PrinterRepositoryImpl(),
  );

  // Features - Transaction
  sl.registerFactory(
    () => TransactionBloc(
      getTransactionsUseCase: sl(),
    ),
  );

  sl.registerLazySingleton(() => GetTransactionsUseCase(sl()));

  sl.registerLazySingleton<TransactionRepository>(
    () => TransactionRepositoryImpl(),
  );

  // Features - Stock Opname
  sl.registerFactory(
    () => StockAdjustmentBloc(
      getStockAdjustmentsUseCase: sl(),
      commitStockChangeUseCase: sl(),
    ),
  );

  sl.registerLazySingleton(() => GetStockAdjustmentsUseCase(sl()));
  sl.registerLazySingleton(() => CommitStockChangeUseCase(sl()));

  sl.registerLazySingleton<StockAdjustmentRepository>(
    () => StockAdjustmentRepositoryImpl(sl()),
  );

  // Features - Kasbon
  sl.registerFactory(
    () => DebtBloc(
      getDebtsUseCase: sl(),
      addDebtUseCase: sl(),
      payDebtUseCase: sl(),
      cancelDebtUseCase: sl(),
    ),
  );

  sl.registerLazySingleton(() => GetDebtsUseCase(sl()));
  sl.registerLazySingleton(() => AddDebtUseCase(sl()));
  sl.registerLazySingleton(() => PayDebtUseCase(sl()));
  sl.registerLazySingleton(() => CancelDebtUseCase(sl()));

  sl.registerLazySingleton<DebtRepository>(() => DebtRepositoryImpl(sl()));

  // Features - Barang masuk
  sl.registerFactory(
      () => PurchaseBloc(getPurchasesUseCase: sl(), savePurchaseUseCase: sl()));
  sl.registerLazySingleton(() => GetPurchasesUseCase(sl()));
  sl.registerLazySingleton(() => SavePurchaseUseCase(sl()));
  sl.registerLazySingleton<PurchaseRepository>(
      () => PurchaseRepositoryImpl(sl()));

  // Features - Pengeluaran
  sl.registerLazySingleton(() => SupplierRepository());
  sl.registerLazySingleton(() => CashRepository());
  sl.registerLazySingleton(() => ProductImportService(sl()));
  sl.registerLazySingleton(() => BarcodeLookup());
  sl.registerFactory(() => CashBloc(sl()));
  sl.registerFactory(() => SupplierBloc(sl()));
  sl.registerFactory(() => ExpenseBloc(
      getExpensesUseCase: sl(),
      saveExpenseUseCase: sl(),
      deleteExpenseUseCase: sl()));
  sl.registerLazySingleton(() => GetExpensesUseCase(sl()));
  sl.registerLazySingleton(() => SaveExpenseUseCase(sl()));
  sl.registerLazySingleton(() => DeleteExpenseUseCase(sl()));
  sl.registerLazySingleton<ExpenseRepository>(() => ExpenseRepositoryImpl());

  // Multi-box operations (sale, void, purchase) — one journal for the app.
  sl.registerLazySingleton(() => OperationJournal());
  sl.registerLazySingleton(() => BackupService(journal: sl()));
  sl.registerFactory(() => CheckoutBloc(completeCheckout: sl()));
  sl.registerLazySingleton(() => CompleteCheckoutUseCase(sl()));
  sl.registerLazySingleton<CheckoutRepository>(
      () => CheckoutRepositoryImpl(sl()));
  sl.registerFactory(() => VoidSaleBloc(voidSale: sl()));
  sl.registerLazySingleton(() => VoidSaleUseCase(sl()));
  sl.registerLazySingleton<VoidSaleRepository>(
      () => VoidSaleRepositoryImpl(sl()));
}
