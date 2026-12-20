import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/local/local_database.dart';
import '../data/local/local_backup_repository.dart';
import '../data/local/local_repositories.dart';
import '../data/repositories/backup_repository.dart';
import '../data/repositories/machine_repository.dart';
import '../data/repositories/record_repository.dart';
import '../data/repositories/store_repository.dart';

/// main() で SharedPreferences を読み込んでから override して注入する。
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('main() で override してください'),
);

final localDatabaseProvider = Provider<LocalDatabase>(
  (ref) => LocalDatabase(ref.watch(sharedPreferencesProvider)),
);

// バックエンドを差し替える場合は以下3つの実装だけを変更する
// (Firebase 版は backend_firebase/ を参照)。

final storeRepositoryProvider = Provider<StoreRepository>(
  (ref) => LocalStoreRepository(ref.watch(localDatabaseProvider)),
);

final machineRepositoryProvider = Provider<MachineRepository>(
  (ref) => LocalMachineRepository(ref.watch(localDatabaseProvider)),
);

final recordRepositoryProvider = Provider<RecordRepository>(
  (ref) => LocalRecordRepository(ref.watch(localDatabaseProvider)),
);

final backupRepositoryProvider = Provider<BackupRepository>(
  (ref) => LocalBackupRepository(ref.watch(localDatabaseProvider)),
);
