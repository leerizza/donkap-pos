import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/service_locator.dart';
import '../../features/billing/presentation/bloc/checkout_bloc.dart';
import '../../features/transaction/presentation/bloc/void_sale_bloc.dart';

import '../../features/billing/presentation/pages/checkout_page.dart';
import '../../features/billing/presentation/pages/home_page.dart';
import '../../features/billing/presentation/pages/scanner_page.dart';
import '../../features/debt/presentation/pages/debt_customer_page.dart';
import '../../features/debt/presentation/pages/debt_list_page.dart';
import '../../features/expense/presentation/pages/expense_page.dart';
import '../../features/inventory/presentation/pages/stock_history_page.dart';
import '../../features/supplier/presentation/pages/supplier_pages.dart';
import '../../features/cash/presentation/pages/cash_page.dart';
import '../../features/product/data/catalog/barcode_lookup.dart';
import '../../features/product/data/import/product_import_service.dart';
import '../../features/product/presentation/pages/product_import_page.dart';
import '../../features/inventory/presentation/pages/restock_page.dart';
import '../../features/product/domain/entities/product.dart';
import '../../features/product/presentation/pages/product_form_page.dart';
import '../../features/product/presentation/pages/product_list_page.dart';
import '../../features/purchase/presentation/pages/purchase_form_page.dart';
import '../../features/purchase/presentation/pages/purchase_list_page.dart';
import '../../features/settings/presentation/pages/more_page.dart';
import '../../features/settings/presentation/pages/printer_page.dart';
import '../../features/shop/presentation/pages/shop_details_page.dart';
import '../../features/stock_opname/presentation/pages/stock_opname_page.dart';
import '../../features/transaction/domain/entities/transaction.dart';
import '../../features/transaction/presentation/pages/sales_report_page.dart';
import '../../features/transaction/presentation/pages/transaction_detail_page.dart';
import 'app_shell.dart';

final _rootKey = GlobalKey<NavigatorState>();

final router = GoRouter(
  navigatorKey: _rootKey,
  initialLocation: '/',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AppShell(navigationShell: shell),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(path: '/', builder: (_, __) => const HomePage()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/products',
            builder: (_, __) => const ProductListPage(),
            routes: [
              GoRoute(
                path: 'add',
                parentNavigatorKey: _rootKey,
                builder: (_, state) => ProductFormPage(
                    initialBarcode: state.extra as String?,
                    lookup: sl<BarcodeLookup>()),
              ),
              GoRoute(
                path: 'edit/:id',
                parentNavigatorKey: _rootKey,
                builder: (_, state) =>
                    ProductFormPage(product: state.extra as Product?),
              ),
              GoRoute(
                path: 'import',
                parentNavigatorKey: _rootKey,
                builder: (_, __) =>
                    ProductImportPage(service: sl<ProductImportService>()),
              ),
              GoRoute(
                path: 'history',
                parentNavigatorKey: _rootKey,
                builder: (_, state) => state.extra is Product
                    ? StockHistoryPage(product: state.extra as Product)
                    : const ProductListPage(),
              ),
            ],
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/report', builder: (_, __) => const SalesReportPage()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/kasbon',
            builder: (_, __) => const DebtListPage(),
            routes: [
              GoRoute(
                path: 'customer',
                parentNavigatorKey: _rootKey,
                builder: (_, state) => DebtCustomerPage(
                    customerName: state.uri.queryParameters['name'] ?? ''),
              ),
            ],
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/more', builder: (_, __) => const MorePage()),
        ]),
      ],
    ),
    GoRoute(
      path: '/checkout',
      parentNavigatorKey: _rootKey,
      builder: (_, __) => BlocProvider(
        create: (_) => sl<CheckoutBloc>(),
        child: const CheckoutPage(),
      ),
    ),
    GoRoute(
      path: '/transaction',
      parentNavigatorKey: _rootKey,
      builder: (_, state) => BlocProvider(
        create: (_) => sl<VoidSaleBloc>(),
        child: TransactionDetailPage(transaction: state.extra as Transaction),
      ),
    ),
    GoRoute(
      path: '/scanner',
      parentNavigatorKey: _rootKey,
      builder: (_, state) =>
          ScannerPage(qris: state.uri.queryParameters['mode'] == 'qris'),
    ),
    GoRoute(
      path: '/purchases',
      parentNavigatorKey: _rootKey,
      builder: (_, __) => const PurchaseListPage(),
      routes: [
        GoRoute(
          path: 'new',
          parentNavigatorKey: _rootKey,
          builder: (_, __) => const PurchaseFormPage(),
        ),
      ],
    ),
    GoRoute(
      path: '/restock',
      parentNavigatorKey: _rootKey,
      builder: (_, __) => const RestockPage(),
    ),
    GoRoute(
      path: '/cash',
      parentNavigatorKey: _rootKey,
      builder: (_, __) => const CashPage(),
      routes: [
        GoRoute(
          path: 'session',
          parentNavigatorKey: _rootKey,
          builder: (_, state) =>
              CashSessionPage(sessionId: state.extra as String? ?? ''),
        ),
      ],
    ),
    GoRoute(
      path: '/suppliers',
      parentNavigatorKey: _rootKey,
      builder: (_, __) => const SupplierListPage(),
      routes: [
        GoRoute(
          path: 'detail',
          parentNavigatorKey: _rootKey,
          builder: (_, state) =>
              SupplierDetailPage(supplierId: state.extra as String? ?? ''),
        ),
      ],
    ),
    GoRoute(
      path: '/expenses',
      parentNavigatorKey: _rootKey,
      builder: (_, __) => const ExpensePage(),
    ),
    GoRoute(
      path: '/stock-opname',
      parentNavigatorKey: _rootKey,
      builder: (_, __) => const StockOpnamePage(),
    ),
    GoRoute(
      path: '/shop',
      parentNavigatorKey: _rootKey,
      builder: (_, __) => const ShopDetailsPage(),
    ),
    GoRoute(
      path: '/printer',
      parentNavigatorKey: _rootKey,
      builder: (_, __) => const PrinterPage(),
    ),
  ],
);
