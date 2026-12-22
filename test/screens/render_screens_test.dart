// Opens every main screen with real widgets, theme and fonts at phone widths
// 320/360/390/412dp (and 360dp at 130% font size). Any layout overflow fails
// the test.
//
// To also save screenshots for visual review:
//   RENDER_SCREENS=build/screens flutter test test/screens
// Output: <dir>/<variant>/<screen>.png at 1.5x (Galaxy J2 Prime density).
import 'package:billing_app/features/cash/data/models/cash_session_model.dart';
import 'package:billing_app/features/purchase/data/models/purchase_model.dart';
import 'package:billing_app/features/supplier/data/models/supplier_model.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:billing_app/config/routes/app_routes.dart';
import 'package:billing_app/core/data/hive_database.dart';
import 'package:billing_app/core/service_locator.dart' as di;
import 'package:billing_app/features/billing/presentation/bloc/billing_bloc.dart';
import 'package:billing_app/features/debt/data/models/debt_model.dart';
import 'package:billing_app/features/expense/data/models/expense_model.dart';
import 'package:billing_app/features/product/data/models/product_model.dart';
import 'package:billing_app/features/shop/data/models/shop_model.dart';
import 'package:billing_app/features/transaction/data/models/transaction_item_model.dart';
import 'package:billing_app/features/transaction/data/models/transaction_model.dart';
import 'package:billing_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../helpers/temp_hive.dart';

final _outDir = Platform.environment['RENDER_SCREENS'];

Future<void> _loadFonts() async {
  Future<ByteData> bytes(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());
  final jakarta = FontLoader('PlusJakartaSans');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    jakarta.addFont(bytes('assets/fonts/PlusJakartaSans-$w.ttf'));
  }
  await jakarta.load();
  final flutterRoot = File(Platform.resolvedExecutable)
      .parent
      .parent
      .parent
      .parent
      .parent
      .parent
      .path; // .../bin/cache/dart-sdk/bin/dart
  final icons = FontLoader('MaterialIcons')
    ..addFont(bytes(
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}

Future<void> _seed() async {
  final now = DateTime.now();
  final products = [
    ('Indomie Goreng', 3500.0, 2800.0, 48, 'Makanan'),
    ('Aqua 600ml', 4000.0, 3000.0, 3, 'Minuman'),
    ('Gula Pasir 1kg', 18000.0, 16000.0, 12, 'Sembako'),
    ('Minyak Goreng 2L', 38000.0, 34500.0, 0, 'Sembako'),
    ('Rokok Surya 12', 26000.0, 0.0, 20, 'Rokok'),
    ('Kopi Kapal Api Sachet', 1500.0, 1150.0, 120, 'Minuman'),
    ('Telur Ayam (butir)', 2200.0, 1900.0, 0, 'Sembako'),
  ];
  for (final (i, p) in products.indexed) {
    await HiveDatabase.productBox.put(
        'p$i',
        ProductModel(
          id: 'p$i',
          name: p.$1,
          barcode: '89900${i}12345',
          price: p.$2,
          costPrice: p.$3,
          stock: p.$4,
          category: p.$5,
          trackStockRaw: i != 6,
          wholesaleMinQty: i == 0 ? 10 : 0,
          wholesalePrice: i == 0 ? 3200 : 0,
          packName: i == 0 ? 'Dus' : '',
          packSize: i == 0 ? 40 : 0,
          unit: i == 0 ? 'bungkus' : '',
          unitsRaw: i == 0
              ? [
                  {
                    'name': 'Dus',
                    'size': 40,
                    'barcode': '8990040',
                    'price': 120000
                  },
                  {'name': 'Renteng', 'size': 5, 'barcode': '', 'price': 0},
                ]
              : null,
        ));
  }
  for (final (id, name, price, cost, stock, weight) in [
    ('w1', 'Telur Ayam Negeri', 28000.0, 25000.0, 12500, true),
    ('w2', 'Beras Curah Pandan Wangi', 14000.0, 12000.0, 4000, true),
    ('w3', 'Kantong Plastik', 500.0, 200.0, 0, false),
  ]) {
    await HiveDatabase.productBox.put(
        id,
        ProductModel(
          id: id,
          name: name,
          barcode: '',
          price: price,
          costPrice: cost,
          stock: stock,
          category: 'Sembako',
          trackStockRaw: weight,
          soldByWeight: weight,
          quickButton: true,
        ));
  }
  await HiveDatabase.shopBox.put(
      'shop_details',
      const ShopModel(
          name: 'Toko Berkah Jaya',
          addressLine1: 'Jl. Melati No. 12',
          addressLine2: 'Bandung',
          phoneNumber: '0812 3456 7890',
          upiId: '',
          footerText: 'Terima kasih'));
  for (var i = 0; i < 6; i++) {
    final at = now.subtract(Duration(hours: i * 3));
    await HiveDatabase.transactionBox.put(
        't$i',
        TransactionModel(
          id: 't$i',
          createdAtMs: at.millisecondsSinceEpoch,
          invoiceNumberRaw: 'INV-${(20 + i).toString().padLeft(4, '0')}',
          paymentMethodRaw: [
            'cash',
            'qris',
            'kasbon',
            'cash',
            'transfer',
            'cash'
          ][i],
          cashReceivedRaw: 50000,
          customerNameRaw: i == 2 ? 'Bu Ani' : '',
          voidedAtMs: i == 4 ? at.millisecondsSinceEpoch : null,
          voidReasonRaw: i == 4 ? 'Salah input' : null,
          itemModels: [
            TransactionItemModel(
                productId: 'p0',
                productName: 'Indomie Goreng',
                price: 3500,
                quantity: 3 + i,
                total: 3500.0 * (3 + i),
                costPrice: 2800,
                stockDeducted: true),
            const TransactionItemModel(
                productId: 'p2',
                productName: 'Gula Pasir 1kg',
                price: 18000,
                quantity: 1,
                total: 18000,
                costPrice: 16000,
                stockDeducted: true),
          ],
          totalAmount: 3500.0 * (3 + i) + 18000,
        ));
  }
  await HiveDatabase.debtBox.put(
      'd1',
      DebtModel(
        id: 'd1',
        customerName: 'Bu Ani',
        phone: '081234567890',
        amount: 28500,
        note: 'Belanja INV-0022',
        createdAtMs:
            now.subtract(const Duration(days: 3)).millisecondsSinceEpoch,
        transactionId: 't2',
        paymentModels: [
          DebtPaymentModel(
              id: 'pay1',
              amount: 10000,
              paidAtMs:
                  now.subtract(const Duration(days: 1)).millisecondsSinceEpoch),
        ],
      ));
  await HiveDatabase.debtBox.put(
      'd2',
      DebtModel(
        id: 'd2',
        customerName: 'Pak Budi Santoso',
        amount: 125000,
        createdAtMs:
            now.subtract(const Duration(days: 9)).millisecondsSinceEpoch,
      ));
  await HiveDatabase.expenseBox.put(
      'e1',
      ExpenseModel(
          id: 'e1',
          category: 'Listrik & Air',
          amount: 150000,
          dateMs: now.millisecondsSinceEpoch));
  await HiveDatabase.supplierBox.put(
      'sup1',
      SupplierModel(
          id: 'sup1',
          name: 'CV Sumber Rejeki Makmur Abadi',
          phone: '0811 2233 4455',
          address: 'Pasar Baru Blok C-12',
          createdAtMs: now.millisecondsSinceEpoch));
  await HiveDatabase.purchaseBox.put(
      'pu1',
      PurchaseModel(
          id: 'pu1',
          supplier: 'CV Sumber Rejeki Makmur Abadi',
          supplierId: 'sup1',
          createdAtMs:
              now.subtract(const Duration(days: 2)).millisecondsSinceEpoch,
          itemModels: const [
            PurchaseItemModel(
                productId: 'p0',
                productName: 'Indomie Goreng',
                quantity: 40,
                unitCost: 2800),
          ]));
  final shiftStart = now.subtract(const Duration(hours: 6));
  await HiveDatabase.cashSessionBox.put(
      'cs1',
      CashSessionModel(
          id: 'cs1',
          openedAtMs: now
              .subtract(const Duration(days: 1, hours: 8))
              .millisecondsSinceEpoch,
          openingBalance: 200000,
          closedAtMs:
              now.subtract(const Duration(days: 1)).millisecondsSinceEpoch,
          countedCash: 452000,
          summaryRaw: const {
            'openingBalance': 200000,
            'cashSales': 310000,
            'kasbonPayments': 25000,
            'cashIn': 0,
            'refunds': 18000,
            'cashOut': 50000,
            'cashExpenses': 15000,
            'nonCashSales': 120000,
          }));
  await HiveDatabase.cashSessionBox.put(
      'cs2',
      CashSessionModel(
          id: 'cs2',
          openedAtMs: shiftStart.millisecondsSinceEpoch,
          openingBalance: 150000,
          entryModels: [
            CashEntryModel(
                id: 'ce1',
                isIn: false,
                amount: 100000,
                note: 'Setor ke bank',
                atMs: now
                    .subtract(const Duration(hours: 1))
                    .millisecondsSinceEpoch),
          ]));
  await HiveDatabase.settingsBox.put('camera_on', false);
  await HiveDatabase.settingsBox
      .put('last_backup_ms', now.millisecondsSinceEpoch);
}

void main() {
  final db = TempHive();
  const rootKey = ValueKey('screen-root');

  setUpAll(() async {
    await _loadFonts();
    await initializeDateFormatting('id_ID');
    // Plugins (printer, camera, vibration) have no host in tests.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/platform', null);
  });

  for (final (width, textScale) in [
    (320.0, 1.0),
    (360.0, 1.0),
    (390.0, 1.0),
    (412.0, 1.0),
    (360.0, 1.3),
  ]) {
    final variant =
        '${width.toInt()}dp${textScale == 1.0 ? '' : '_teks${(textScale * 100).round()}'}';
    testWidgets('screens fit at $variant', (tester) async {
      // flutter_test draws shadows as solid outlines unless told otherwise.
      debugDisableShadows = false;
      await tester.runAsync(() async {
        await db.open();
        await _seed();
        await di.sl.reset();
        await di.init();
      });
      tester.view.devicePixelRatio = 1.5;
      tester.view.physicalSize = Size(width * 1.5, 640 * 1.5);
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester
          .pumpWidget(const RepaintBoundary(key: rootKey, child: MyApp()));

      Future<void> settle() async {
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Future<void> snap(String name) async {
        await settle();
        if (_outDir == null) return;
        final boundary =
            tester.renderObject<RenderRepaintBoundary>(find.byKey(rootKey));
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1.5);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('$_outDir/$variant/$name.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(png!.buffer.asUint8List());
        });
      }

      Future<void> go(String path, String name, {Object? extra}) async {
        router.go(path, extra: extra);
        await snap(name);
      }

      await go('/', '01_kasir_kosong');
      final billing =
          tester.element(find.byType(Scaffold).first).read<BillingBloc>();
      final products = HiveDatabase.productBox.values.toList();
      billing
        ..add(AddProductToCartEvent(products[0], quantity: 12))
        ..add(AddProductToCartEvent(products[2]))
        ..add(AddProductToCartEvent(products[5], quantity: 4));
      await go('/', '02_kasir_keranjang');
      await tester.tap(find.text('Telur Ayam Negeri'));
      await snap('22_timbang');
      await tester.enterText(find.byType(TextField).last, '0,3');
      await snap('23_timbang_ketik');
      await tester.tap(find.text('Masukkan ke keranjang'));
      await go('/', '24_kasir_timbangan');
      await go('/checkout', '03_pembayaran');
      await go('/products', '04_produk');
      await go('/products/add', '05_tambah_produk');
      await go('/report', '06_laporan');
      await go('/kasbon', '07_kasbon');
      await go('/kasbon/customer?name=Bu Ani', '08_kasbon_pelanggan');
      await go('/more', '09_lainnya');
      await go('/purchases/new', '10_barang_masuk');
      await go('/transaction', '11_detail_transaksi',
          extra: HiveDatabase.transactionBox.get('t0'));
      await go('/stock-opname', '12_stock_opname');
      await go('/expenses', '13_pengeluaran');
      final p0 = HiveDatabase.productBox.get('p0');
      await go('/products/edit/p0', '14_ubah_produk_satuan', extra: p0);
      await go('/products/history', '15_riwayat_stok', extra: p0);
      await go('/suppliers', '16_supplier');
      await go('/suppliers/detail', '17_supplier_detail', extra: 'sup1');
      await go('/cash', '18_kas_harian');
      await go('/cash/session', '19_tutup_kasir', extra: 'cs1');
      await go('/restock', '20_saran_belanja');
      await go('/products/import', '21_impor_produk');
      final w1 = HiveDatabase.productBox.get('w1');
      await go('/products/edit/w1', '25_ubah_produk_timbangan', extra: w1);
      await go('/products/history', '26_riwayat_stok_timbangan', extra: w1);
      expect(billing.state.cartItems.any((c) => c.product.id == 'w1'), isTrue);
      expect(
          billing.state.cartItems
              .firstWhere((c) => c.product.id == 'w1')
              .quantity,
          300);

      debugDisableShadows = true;
      await tester.runAsync(db.dispose);
    });
  }
}
