import 'package:uuid/uuid.dart';

import '../../core/csv_codec.dart' as csv;
import '../../core/stats_calculator.dart';
import '../../models/game_record.dart';
import '../../models/machine.dart';
import '../../models/machine_category.dart';
import '../../models/store.dart';
import '../repositories/backup_repository.dart';
import 'local_database.dart';

class LocalBackupRepository implements BackupRepository {
  LocalBackupRepository(this._db);
  final LocalDatabase _db;
  static const _uuid = Uuid();

  @override
  String exportCsv() => csv.exportCsv(
        stores: _db.stores,
        machines: _db.machines,
        records: _db.records,
      );

  @override
  Future<ImportSummary> importRows(List<csv.CsvRow> rows) async {
    final now = DateTime.now();
    String norm(String s) => s.trim();

    final storeByName = {for (final s in _db.stores) norm(s.name): s};
    final machineByKey = {
      for (final m in _db.machines) '${m.storeId}\u0001${norm(m.name)}': m,
    };
    final existingKeys = {
      for (final r in _db.records)
        csv.recordKey(
          date: r.date,
          storeName: r.storeName,
          machineName: r.machineName,
          amount: r.amount,
          investment: r.investment,
          payout: r.payout,
          memo: r.memo,
        ),
    };

    var addedStores = 0, addedMachines = 0, addedRecords = 0, skipped = 0;

    Store storeFor(String name) {
      return storeByName.putIfAbsent(norm(name), () {
        addedStores++;
        final s = Store(id: _uuid.v4(), name: norm(name), createdAt: now, updatedAt: now);
        _db.stores.add(s);
        return s;
      });
    }

    Machine machineFor(Store store, String name, MachineCategory? category) {
      return machineByKey.putIfAbsent('${store.id}\u0001${norm(name)}', () {
        addedMachines++;
        final m = Machine(
          id: _uuid.v4(),
          storeId: store.id,
          name: norm(name),
          category: category ?? MachineCategory.pachinko,
          createdAt: now,
          updatedAt: now,
        );
        _db.machines.add(m);
        return m;
      });
    }

    for (final row in rows) {
      final store = storeFor(row.storeName);
      final machineName = row.machineName;
      final machine = machineName == null
          ? null
          : machineFor(store, machineName, row.category);
      if (!row.isRecord || machine == null) continue;

      final key = csv.recordKey(
        date: row.date!,
        storeName: store.name,
        machineName: machine.name,
        amount: row.amount!,
        investment: row.investment,
        payout: row.payout,
        memo: row.memo,
      );
      if (!existingKeys.add(key)) {
        skipped++;
        continue;
      }
      _db.records.add(GameRecord(
        id: _uuid.v4(),
        date: row.date!,
        storeId: store.id,
        storeName: store.name,
        machineId: machine.id,
        machineName: machine.name,
        category: row.category ?? machine.category,
        investment: row.investment,
        payout: row.payout,
        amount: row.amount!,
        result: resultFromAmount(row.amount!),
        memo: row.memo,
        createdAt: now,
        updatedAt: now,
      ));
      addedRecords++;
    }

    if (addedStores + addedMachines + addedRecords > 0) await _db.commit();
    return ImportSummary(
      addedRecords: addedRecords,
      skippedRecords: skipped,
      addedStores: addedStores,
      addedMachines: addedMachines,
    );
  }
}
