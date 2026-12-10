import 'package:billing_app/core/data/backup_codec.dart';
import 'package:billing_app/core/data/hive_database.dart';
import 'package:billing_app/core/data/operation_journal.dart';
import 'package:billing_app/core/utils/backup_service.dart';
import 'package:billing_app/features/purchase/data/models/purchase_model.dart';
import 'package:billing_app/features/purchase/data/repositories/purchase_repository_impl.dart';
import 'package:billing_app/features/purchase/domain/entities/purchase.dart';
import 'package:billing_app/features/supplier/data/repositories/supplier_repository.dart';
import 'package:billing_app/features/supplier/data/supplier_directory.dart';
import 'package:billing_app/features/supplier/domain/entities/supplier.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/temp_hive.dart';

void main() {
  final db = TempHive();
  late OperationJournal journal;

  setUp(() async {
    await db.open();
    journal = OperationJournal();
    await TempHive.product('a', stock: 5);
  });
  tearDown(() => db.dispose());

  Purchase purchase(String id, String supplier) => Purchase(
        id: id,
        supplier: supplier,
        createdAt: DateTime(2026, 12, 1),
        items: const [
          PurchaseItem(
              productId: 'a', productName: 'A', quantity: 1, unitCost: 1000)
        ],
      );

  test('nama supplier lama jadi data supplier; nama tetap tersimpan', () async {
    for (final (id, name) in [
      ('p1', 'CV Maju'),
      ('p2', ' cv  maju '),
      ('p3', 'Toko Sinar'),
      ('p4', ''),
    ]) {
      await HiveDatabase.purchaseBox.put(
          id,
          PurchaseModel(
              id: id,
              supplier: name,
              createdAtMs: DateTime(2026, 11, 1).millisecondsSinceEpoch,
              itemModels: const []));
    }
    expect(await SupplierMigration.run(journal), 2);
    expect(await SupplierMigration.run(journal), 0);
    expect(HiveDatabase.supplierBox.length, 2);
    final p1 = HiveDatabase.purchaseBox.get('p1')!;
    final p2 = HiveDatabase.purchaseBox.get('p2')!;
    expect(p1.supplierId, isNotEmpty);
    expect(p2.supplierId, p1.supplierId);
    expect(p2.supplier, ' cv  maju ');
    expect(HiveDatabase.purchaseBox.get('p4')!.supplierId, isEmpty);
  });

  test('barang masuk dengan nama baru membuat supplier sekali saja', () async {
    final repo = PurchaseRepositoryImpl(journal);
    await repo.commitPurchase(purchase('b1', 'CV Maju'));
    await repo.commitPurchase(purchase('b2', 'cv maju'));
    await repo.commitPurchase(purchase('b1', 'CV Maju'));
    expect(HiveDatabase.supplierBox.length, 1);
    final id = HiveDatabase.supplierBox.values.single.id;
    expect(HiveDatabase.purchaseBox.values.map((p) => p.supplierId).toSet(),
        {id});
  });

  test('nama supplier ganda ditolak, nama wajib diisi', () async {
    final repo = SupplierRepository();
    final a = await repo.save(
        Supplier(id: 's1', name: 'CV Maju', createdAt: DateTime(2026)));
    expect(a.isRight(), isTrue);
    final dup = await repo.save(
        Supplier(id: 's2', name: ' cv maju', createdAt: DateTime(2026)));
    expect(dup.getLeft().toNullable()!.message, contains('sudah ada'));
    final empty = await repo
        .save(Supplier(id: 's3', name: '  ', createdAt: DateTime(2026)));
    expect(empty.isLeft(), isTrue);
    // Ubah supplier sendiri dengan nama yang sama boleh.
    final edit = await repo.save(Supplier(
        id: 's1', name: 'CV Maju', phone: '0812', createdAt: DateTime(2026)));
    expect(edit.isRight(), isTrue);
  });

  test('supplier dan tautan pembelian ikut backup', () async {
    await PurchaseRepositoryImpl(journal)
        .commitPurchase(purchase('b1', 'CV Maju'));
    final json = BackupService.encodeCurrent();
    await HiveDatabase.supplierBox.clear();
    await BackupService.replaceAll(BackupCodec.decode(json));
    final s = HiveDatabase.supplierBox.values.single;
    expect(HiveDatabase.purchaseBox.get('b1')!.supplierId, s.id);
  });
}
