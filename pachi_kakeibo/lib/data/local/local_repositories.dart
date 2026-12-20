import 'package:uuid/uuid.dart';

import '../../models/game_record.dart';
import '../../models/machine.dart';
import '../../models/machine_category.dart';
import '../../models/store.dart';
import '../repositories/machine_repository.dart';
import '../repositories/record_repository.dart';
import '../repositories/store_repository.dart';
import 'local_database.dart';

const _uuid = Uuid();

int _byName(String a, String b) => a.compareTo(b);

class LocalStoreRepository implements StoreRepository {
  LocalStoreRepository(this._db);
  final LocalDatabase _db;

  @override
  Stream<List<Store>> watchStores() => _db.watch(
        () => [..._db.stores]..sort((a, b) => _byName(a.name, b.name)),
      );

  @override
  Future<Store> addStore(String name) async {
    final now = DateTime.now();
    final store =
        Store(id: _uuid.v4(), name: name, createdAt: now, updatedAt: now);
    _db.stores.add(store);
    await _db.commit();
    return store;
  }

  @override
  Future<void> updateStore(String storeId, String name) async {
    _db.stores = [
      for (final s in _db.stores)
        s.id == storeId ? s.copyWith(name: name, updatedAt: DateTime.now()) : s,
    ];
    await _db.commit();
  }

  @override
  Future<void> deleteStore(String storeId) async {
    // 機種の登録も消すが、過去の収支記録は店舗名・機種名を保持したまま残す
    _db.stores.removeWhere((s) => s.id == storeId);
    _db.machines.removeWhere((m) => m.storeId == storeId);
    await _db.commit();
  }
}

class LocalMachineRepository implements MachineRepository {
  LocalMachineRepository(this._db);
  final LocalDatabase _db;

  @override
  Stream<List<Machine>> watchMachines(String storeId) => _db.watch(
        () => _db.machines.where((m) => m.storeId == storeId).toList()
          ..sort((a, b) => _byName(a.name, b.name)),
      );

  @override
  Future<Machine> addMachine(
    String storeId,
    String name,
    MachineCategory category,
  ) async {
    final added = await addMachines(storeId, [(name, category)]);
    return added.single;
  }

  @override
  Future<List<Machine>> addMachines(
    String storeId,
    List<(String, MachineCategory)> items,
  ) async {
    final now = DateTime.now();
    final added = [
      for (final (name, category) in items)
        Machine(
          id: _uuid.v4(),
          storeId: storeId,
          name: name,
          category: category,
          createdAt: now,
          updatedAt: now,
        ),
    ];
    _db.machines.addAll(added);
    await _db.commit();
    return added;
  }

  @override
  Future<void> updateMachine(
    String storeId,
    String machineId,
    String name,
    MachineCategory category,
  ) async {
    _db.machines = [
      for (final m in _db.machines)
        m.id == machineId
            ? m.copyWith(
                name: name, category: category, updatedAt: DateTime.now())
            : m,
    ];
    await _db.commit();
  }

  @override
  Future<void> deleteMachine(String storeId, String machineId) async {
    _db.machines.removeWhere((m) => m.id == machineId);
    await _db.commit();
  }
}

class LocalRecordRepository implements RecordRepository {
  LocalRecordRepository(this._db);
  final LocalDatabase _db;

  @override
  Stream<List<GameRecord>> watchRecords() => _db.watch(
        () => [..._db.records]..sort((a, b) {
            final byDate = b.date.compareTo(a.date);
            return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
          }),
      );

  @override
  Future<GameRecord> addRecord(GameRecord record) async {
    final now = DateTime.now();
    final saved = record.copyWith(id: _uuid.v4(), createdAt: now, updatedAt: now);
    _db.records.add(saved);
    await _db.commit();
    return saved;
  }

  @override
  Future<void> updateRecord(GameRecord record) async {
    final updated = record.copyWith(updatedAt: DateTime.now());
    _db.records = [
      for (final r in _db.records) r.id == record.id ? updated : r,
    ];
    await _db.commit();
  }

  @override
  Future<void> deleteRecord(String recordId) async {
    _db.records.removeWhere((r) => r.id == recordId);
    await _db.commit();
  }
}
