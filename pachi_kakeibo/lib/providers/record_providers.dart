import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/record_filter.dart';
import '../models/game_record.dart';
import 'repository_providers.dart';

export '../core/record_filter.dart';

/// 全収支記録(日付の新しい順)
final allRecordsProvider = StreamProvider<List<GameRecord>>((ref) {
  return ref.watch(recordRepositoryProvider).watchRecords();
});

/// 収支表・集計画面で共有するフィルタ条件
final recordFilterProvider =
    StateProvider<RecordFilter>((ref) => const RecordFilter());

/// フィルタ条件に合う収支記録
final filteredRecordsProvider = Provider<AsyncValue<List<GameRecord>>>((ref) {
  final filter = ref.watch(recordFilterProvider);
  return ref
      .watch(allRecordsProvider)
      .whenData((records) => records.where(filter.matches).toList());
});
