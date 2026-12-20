import 'package:flutter_test/flutter_test.dart';
import 'package:pachi_kakeibo/core/stats_calculator.dart';
import 'package:pachi_kakeibo/data/local/local_database.dart';
import 'package:pachi_kakeibo/data/local/local_repositories.dart';
import 'package:pachi_kakeibo/models/game_record.dart';
import 'package:pachi_kakeibo/models/machine_category.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('登録したデータは保存され、再読み込みしても残る', () async {
    final prefs = await SharedPreferences.getInstance();
    final db = LocalDatabase(prefs);
    final stores = LocalStoreRepository(db);
    final machines = LocalMachineRepository(db);
    final records = LocalRecordRepository(db);

    final store = await stores.addStore('テスト店');
    final added = await machines.addMachines(store.id, [
      ('e機種A', MachineCategory.pachinko),
      ('L機種B', MachineCategory.slot),
    ]);
    final now = DateTime.now();
    await records.addRecord(GameRecord(
      id: '',
      date: DateTime(2026, 12, 20),
      storeId: store.id,
      storeName: store.name,
      machineId: added.first.id,
      machineName: added.first.name,
      category: added.first.category,
      investment: 10000,
      payout: 25000,
      amount: 15000,
      result: resultFromAmount(15000),
      createdAt: now,
      updatedAt: now,
    ));

    final reloaded = LocalDatabase(prefs);
    expect(reloaded.stores.single.name, 'テスト店');
    expect(reloaded.machines.map((m) => m.name), ['e機種A', 'L機種B']);
    expect(reloaded.records.single.amount, 15000);
    expect(reloaded.records.single.id, isNotEmpty);
  });

  test('watch は購読時と変更時に最新の一覧を流す', () async {
    final db = LocalDatabase(await SharedPreferences.getInstance());
    final stores = LocalStoreRepository(db);
    final emitted = <List<String>>[];
    final sub = stores
        .watchStores()
        .listen((list) => emitted.add(list.map((s) => s.name).toList()));
    await Future<void>.delayed(Duration.zero);
    await stores.addStore('B店');
    await stores.addStore('A店');
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    expect(emitted, [
      <String>[],
      ['B店'],
      ['A店', 'B店'],
    ]);
  });

  test('店舗を削除すると機種も消えるが、記録は残る', () async {
    final db = LocalDatabase(await SharedPreferences.getInstance());
    final store = await LocalStoreRepository(db).addStore('消す店');
    final m = await LocalMachineRepository(db)
        .addMachine(store.id, 'P機種', MachineCategory.pachinko);
    final now = DateTime.now();
    await LocalRecordRepository(db).addRecord(GameRecord(
      id: '',
      date: now,
      storeId: store.id,
      storeName: store.name,
      machineId: m.id,
      machineName: m.name,
      category: m.category,
      amount: -1000,
      result: resultFromAmount(-1000),
      createdAt: now,
      updatedAt: now,
    ));
    await LocalStoreRepository(db).deleteStore(store.id);
    expect(db.stores, isEmpty);
    expect(db.machines, isEmpty);
    expect(db.records.single.storeName, '消す店');
  });
}
