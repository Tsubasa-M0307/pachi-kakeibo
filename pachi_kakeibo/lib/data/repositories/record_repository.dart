import '../../models/game_record.dart';

/// 収支記録リポジトリの抽象インターフェース
abstract class RecordRepository {
  /// 全記録を日付の新しい順で監視する。
  /// 絞り込みは core/record_filter.dart の純粋関数で行う
  /// (個人の記録件数ならクライアント側の絞り込みで十分で、バックエンドに依存しない)。
  Stream<List<GameRecord>> watchRecords();

  /// 収支記録を新規登録する(id は保存時に採番)
  Future<GameRecord> addRecord(GameRecord record);

  /// 収支記録を更新する
  Future<void> updateRecord(GameRecord record);

  /// 収支記録を削除する
  Future<void> deleteRecord(String recordId);
}
