import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/machine.dart';
import 'repository_providers.dart';

/// 指定店舗の機種一覧を監視する
final machinesProvider =
    StreamProvider.family<List<Machine>, String>((ref, storeId) {
  return ref.watch(machineRepositoryProvider).watchMachines(storeId);
});
