import '../models/game_record.dart';

/// 収支表・集計で使うフィルタ条件(Riverpod/バックエンド非依存)
class RecordFilter {
  final DateTime? from;
  final DateTime? to;
  final String? storeId;
  final String? machineId;

  const RecordFilter({this.from, this.to, this.storeId, this.machineId});

  bool get isEmpty =>
      from == null && to == null && storeId == null && machineId == null;

  RecordFilter copyWith({
    DateTime? from,
    DateTime? to,
    String? storeId,
    String? machineId,
    bool clearPeriod = false,
    bool clearStore = false,
    bool clearMachine = false,
  }) {
    return RecordFilter(
      from: clearPeriod ? null : (from ?? this.from),
      to: clearPeriod ? null : (to ?? this.to),
      storeId: clearStore ? null : (storeId ?? this.storeId),
      machineId: clearMachine ? null : (machineId ?? this.machineId),
    );
  }

  /// 記録が条件に合うか。期間は日付単位で、from/to の日を含む。
  bool matches(GameRecord r) {
    final day = DateTime(r.date.year, r.date.month, r.date.day);
    if (from != null &&
        day.isBefore(DateTime(from!.year, from!.month, from!.day))) {
      return false;
    }
    if (to != null && day.isAfter(DateTime(to!.year, to!.month, to!.day))) {
      return false;
    }
    if (storeId != null && r.storeId != storeId) return false;
    if (machineId != null && r.machineId != machineId) return false;
    return true;
  }
}
