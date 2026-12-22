import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'config/routes/app_routes.dart';
import 'core/data/hive_database.dart';
import 'core/data/operation_journal.dart';
import 'core/utils/backup_service.dart';
import 'features/inventory/data/stock_ledger_migration.dart';
import 'features/product/data/stock_tracking_migration.dart';
import 'features/supplier/data/supplier_directory.dart';
import 'features/supplier/presentation/bloc/supplier_bloc.dart';
import 'features/cash/presentation/bloc/cash_bloc.dart';
import 'core/service_locator.dart' as di;
import 'core/theme/app_theme.dart';
import 'core/widgets/startup_error_app.dart';
import 'features/billing/presentation/bloc/billing_bloc.dart';
import 'features/debt/presentation/bloc/debt_bloc.dart';
import 'features/expense/presentation/bloc/expense_bloc.dart';
import 'features/purchase/presentation/bloc/purchase_bloc.dart';
import 'features/product/presentation/bloc/product_bloc.dart';
import 'features/settings/presentation/bloc/printer_bloc.dart';
import 'features/settings/presentation/bloc/printer_event.dart';
import 'features/shop/presentation/bloc/shop_bloc.dart';
import 'features/stock_opname/presentation/bloc/stock_adjustment_bloc.dart';
import 'features/transaction/presentation/bloc/transaction_bloc.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await initializeDateFormatting('id_ID');
  try {
    await HiveDatabase.init();
    await di.init();
    // Order matters: finish an interrupted restore, then interrupted
    // sales/voids/purchases, then migrate legacy products.
    await BackupService.recoverInterruptedRestore();
    await di.sl<OperationJournal>().recover();
    await StockTrackingMigration.run();
    await StockLedgerMigration.run(di.sl<OperationJournal>());
    await SupplierMigration.run(di.sl<OperationJournal>());
  } catch (e, st) {
    debugPrintStack(stackTrace: st, label: '$e');
    runApp(StartupErrorApp(error: e));
    return;
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ProductBloc>(
            create: (_) => di.sl<ProductBloc>()..add(LoadProducts())),
        BlocProvider<ShopBloc>(
            create: (_) => di.sl<ShopBloc>()..add(LoadShopEvent())),
        BlocProvider<BillingBloc>(
            create: (_) => BillingBloc(getProductByBarcodeUseCase: di.sl())),
        BlocProvider<PrinterBloc>(
            create: (_) => di.sl<PrinterBloc>()..add(InitPrinterEvent())),
        BlocProvider<TransactionBloc>(
            create: (_) =>
                di.sl<TransactionBloc>()..add(const LoadTransactionsEvent())),
        BlocProvider<StockAdjustmentBloc>(
            create: (_) => di.sl<StockAdjustmentBloc>()),
        BlocProvider<DebtBloc>(
            create: (_) => di.sl<DebtBloc>()..add(LoadDebts())),
        BlocProvider<PurchaseBloc>(
            create: (_) => di.sl<PurchaseBloc>()..add(LoadPurchases())),
        BlocProvider<CashBloc>(
            create: (_) => di.sl<CashBloc>()..add(LoadCash())),
        BlocProvider<SupplierBloc>(
            create: (_) => di.sl<SupplierBloc>()..add(LoadSuppliers())),
        BlocProvider<ExpenseBloc>(
            create: (_) => di.sl<ExpenseBloc>()..add(LoadExpenses())),
      ],
      child: MaterialApp.router(
        title: 'Donkap POS',
        theme: AppTheme.lightTheme,
        routerConfig: router,
        builder: (context, child) => BlocListener<ProductBloc, ProductState>(
          listenWhen: (a, b) => a.products != b.products,
          listener: (context, state) => context
              .read<BillingBloc>()
              .add(SyncCartProductsEvent(state.products)),
          child: child!,
        ),
        debugShowCheckedModeBanner: false,
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
      ),
    );
  }
}
