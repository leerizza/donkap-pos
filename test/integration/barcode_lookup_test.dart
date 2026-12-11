import 'package:billing_app/core/data/hive_database.dart';
import 'package:billing_app/features/product/data/catalog/barcode_lookup.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/temp_hive.dart';

const found = '{"code":"0089686386219","product":{"brands":"indofood",'
    '"product_name":"Racik bumbu tumis",'
    '"product_name_id":"Racik Bumbu Instan Tumis","quantity":"22 g",'
    '"categories_tags":["en:condiments","en:plant-based-foods"]},'
    '"status":1}';

void main() {
  final db = TempHive();
  setUp(db.open);
  tearDown(db.dispose);

  test('mi instan bukan minuman', () {
    final s = BarcodeLookup.parse('{"status":1,"product":{"product_name":'
        '"Indomie Mi Goreng","brands":"Indofood, indomie","categories_tags":'
        '["en:plant-based-foods-and-beverages","en:instant-noodles"]}}')!;
    expect(s.category, 'Makanan');
  });

  test('nama disusun dari merek + nama + isi; kategori ditebak', () {
    final s = BarcodeLookup.parse(found)!;
    expect(s.name, 'Indofood Racik Bumbu Instan Tumis 22 g');
    expect(s.category, 'Makanan');
    expect(BarcodeLookup.parse('{"status":0}'), isNull);
    expect(BarcodeLookup.parse('bukan json'), isNull);
    expect(
        BarcodeLookup.parse('{"status":1,"product":{"product_name":"Susu",'
                '"brands":"Ultra jaya","quantity":"1pcs",'
                '"categories_tags":["en:beverages"]}}')!
            .name,
        'Ultra Jaya Susu');
  });

  test('hanya barcode dikirim; hasil (juga tidak ketemu) disimpan', () async {
    final asked = <Uri>[];
    final lookup = BarcodeLookup(fetch: (uri) async {
      asked.add(uri);
      return uri.path.contains('089686386219') ? found : '{"status":0}';
    });
    expect((await lookup.lookup('089686386219'))!.name, contains('Tumis'));
    expect(await lookup.lookup('089686386219'), isNotNull);
    expect(await lookup.lookup('12345678'), isNull);
    expect(await lookup.lookup('12345678'), isNull);
    expect(asked, hasLength(2));
    expect(asked.first.host, 'world.openfoodfacts.org');
    expect(asked.first.queryParameters.keys, ['fields']);
  });

  test('offline tidak disimpan; kode bukan EAN dan saklar mati tidak dicari',
      () async {
    var calls = 0;
    var online = false;
    final lookup = BarcodeLookup(fetch: (uri) async {
      calls++;
      if (!online) throw Exception('offline');
      return found;
    });
    expect(await lookup.lookup('089686386219'), isNull);
    online = true;
    expect(await lookup.lookup('089686386219'), isNotNull);
    expect(await lookup.lookup('ABC-12'), isNull);
    await BarcodeLookup.setEnabled(false);
    await HiveDatabase.settingsBox.clear();
    await BarcodeLookup.setEnabled(false);
    expect(await lookup.lookup('089686386219'), isNull);
    expect(calls, 2);
  });
}
