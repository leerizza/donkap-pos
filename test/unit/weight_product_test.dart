import 'package:billing_app/core/utils/app_formatters.dart';
import 'package:billing_app/core/utils/receipt_service.dart';
import 'package:billing_app/features/billing/domain/entities/cart_item.dart';
import 'package:billing_app/features/product/domain/entities/product.dart';
import 'package:billing_app/features/product/domain/stock_rules.dart';
import 'package:billing_app/features/purchase/domain/entities/purchase.dart';
import 'package:billing_app/features/transaction/domain/entities/transaction_item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

const _telur = Product(
    id: 't',
    name: 'Telur',
    barcode: '',
    price: 28000,
    costPrice: 25000,
    stock: 3500,
    soldByWeight: true);

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  group('harga timbangan dibulatkan ke Rp 100', () {
    test('¼ dan ½ kg', () {
      expect(_telur.lineTotal(250), 7000);
      expect(_telur.lineTotal(500), 14000);
      expect(_telur.lineTotal(1000), 28000);
    });

    test('berat tidak bulat', () {
      expect(_telur.lineTotal(300), 8400);
      const beras = Product(
          id: 'b', name: 'Beras', barcode: '', price: 14500, soldByWeight: true);
      expect(beras.lineTotal(333), 4800); // 4.828,5
      expect(beras.lineTotal(1250), 18100); // 18.125
      expect(beras.lineTotal(1100), 16000); // 15.950 → naik
    });

    test('grosir dan satuan besar tidak berlaku', () {
      final p = _telur.copyWith(
          wholesaleMinQty: 2,
          wholesalePrice: 20000,
          extraUnits: const [ProductUnit(name: 'Peti', size: 15)]);
      expect(p.hasWholesale, isFalse);
      expect(p.units, isEmpty);
      expect(p.lineTotal(2000), 56000);
    });
  });

  group('beli sesuai uang', () {
    test('total sama persis dengan uang yang diminta', () {
      for (final amount in <double>[5000, 10000, 20000, 7500, 3300]) {
        final g = _telur.gramsForAmount(amount);
        expect(_telur.lineTotal(g), amount, reason: 'Rp $amount → $g g');
      }
      expect(_telur.gramsForAmount(10000), closeTo(357, 2));
    });

    test('harga mahal per kg tetap pas', () {
      const daging = Product(
          id: 'd', name: 'Daging', barcode: '', price: 135000, soldByWeight: true);
      for (final amount in <double>[20000, 50000, 12300]) {
        expect(daging.lineTotal(daging.gramsForAmount(amount)), amount);
      }
    });
  });

  group('ketik berat', () {
    test('format yang diterima', () {
      expect(AppFormatters.parseKg('0,25'), 250);
      expect(AppFormatters.parseKg('0.5'), 500);
      expect(AppFormatters.parseKg('1/4'), 250);
      expect(AppFormatters.parseKg('½'), 500);
      expect(AppFormatters.parseKg('2 kg'), 2000);
      expect(AppFormatters.parseKg('1,125'), 1125);
    });

    test('yang ditolak', () {
      for (final t in ['', '0', 'abc', '1/0', '-1', ',5,']) {
        expect(AppFormatters.parseKg(t), isNull, reason: t);
      }
    });

    test('tampilan kg', () {
      expect(AppFormatters.kg(250), '0,25 kg');
      expect(AppFormatters.kg(1500), '1,5 kg');
      expect(AppFormatters.kg(25000), '25 kg');
      expect(_telur.qtyWithUnit(3500), '3,5 kg');
      expect(_telur.parseQty('0'), 0);
      expect(_telur.parseQty('3,5'), 3500);
    });
  });

  test('stok menipis memakai 5 kg, bukan 5 gram', () {
    expect(_telur.copyWith(stock: 5000).isLowStock, isTrue);
    expect(_telur.copyWith(stock: 5001).isLowStock, isFalse);
  });

  test('pesan stok kurang dalam kg', () {
    expect(StockRules.sellProblem(_telur, 4000),
        'Stok Telur tidak cukup. Sisa 3,5 kg.');
    expect(StockRules.sellProblem(_telur, 3500), isNull);
  });

  test('baris keranjang: harga per kg, bukan grosir', () {
    const c = CartItem(product: _telur, quantity: 250);
    expect(c.total, 7000);
    expect(c.unitPrice, 28000);
    expect(c.isWholesale, isFalse);
  });

  test('modal & jumlah barang di riwayat penjualan dan barang masuk', () {
    const sold = TransactionItem(
        productId: 't',
        productName: 'Telur',
        price: 28000,
        quantity: 250,
        total: 7000,
        costPrice: 25000,
        priceBasis: 1000);
    expect(sold.totalCost, 6250);
    expect(sold.pieces, 1);
    expect(sold.qtyText, '0,25 kg');
    const bought = PurchaseItem(
        productId: 't',
        productName: 'Telur',
        quantity: 15000,
        unitCost: 25000,
        priceBasis: 1000);
    expect(bought.total, 375000);
    expect(bought.qtyText, '15 kg');
  });

  test('struk: baris timbangan muat 32 karakter', () {
    final lines = ReceiptService.itemLines('Telur Ayam Negeri', 250, 28000, 7000,
        weight: '0,25 kg');
    expect(lines.first, 'Telur Ayam Negeri');
    expect(lines.last, contains('0,25 kg @28.000'));
    expect(lines.last, endsWith('7.000'));
    expect(lines.every((l) => l.length <= 32), isTrue);
  });
}
