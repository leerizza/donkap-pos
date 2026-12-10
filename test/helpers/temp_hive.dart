import 'dart:io';

import 'package:billing_app/core/data/hive_database.dart';
import 'package:billing_app/features/product/data/models/product_model.dart';
import 'package:hive/hive.dart';

/// A throw-away Hive database in the system temp folder. Never touches real
/// merchant data.
class TempHive {
  late Directory dir;

  Future<void> open() async {
    dir = await Directory.systemTemp.createTemp('donkap_test_');
    Hive.init(dir.path);
    HiveDatabase.registerAdapters();
    await HiveDatabase.openBoxes();
  }

  /// Simulates the app being killed and started again on the same files.
  Future<void> restart() async {
    await Hive.close();
    Hive.init(dir.path);
    await HiveDatabase.openBoxes();
  }

  Future<void> dispose() async {
    await Hive.deleteFromDisk();
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  static Future<ProductModel> product(String id,
      {int stock = 10,
      bool? track = true,
      double price = 5000,
      double cost = 3000}) async {
    final p = ProductModel(
      id: id,
      name: 'Produk $id',
      barcode: 'bc-$id',
      price: price,
      stock: stock,
      costPrice: cost,
      trackStockRaw: track,
    );
    await HiveDatabase.productBox.put(id, p);
    return p;
  }
}
