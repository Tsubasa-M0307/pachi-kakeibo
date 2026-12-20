import '../models/game_record.dart';
import '../models/game_result.dart';

/// 集計結果(勝率・合計収支・平均収支・件数)
class RecordStats {
  final int totalCount;
  final int winCount;
  final int loseCount;
  final int drawCount;
  final int totalAmount;

  const RecordStats({
    required this.totalCount,
    required this.winCount,
    required this.loseCount,
    required this.drawCount,
    required this.totalAmount,
  });

  /// 勝率(勝ち回数 / 総回数)。総回数0の場合は0を返す。
  double get winRate => totalCount == 0 ? 0 : winCount / totalCount;

  /// 平均収支。総回数0の場合は0を返す。
  double get averageAmount => totalCount == 0 ? 0 : totalAmount / totalCount;

  static const empty = RecordStats(
    totalCount: 0,
    winCount: 0,
    loseCount: 0,
    drawCount: 0,
    totalAmount: 0,
  );
}

/// 収支記録のリストから集計結果を計算する純粋関数。
/// UI/バックエンドに依存しないため、将来Web版でもそのまま再利用できる。
RecordStats calculateStats(List<GameRecord> records) {
  if (records.isEmpty) return RecordStats.empty;

  var winCount = 0;
  var loseCount = 0;
  var drawCount = 0;
  var totalAmount = 0;

  for (final record in records) {
    switch (record.result) {
      case GameResult.win:
        winCount++;
        break;
      case GameResult.lose:
        loseCount++;
        break;
      case GameResult.draw:
        drawCount++;
        break;
    }
    totalAmount += record.amount;
  }

  return RecordStats(
    totalCount: records.length,
    winCount: winCount,
    loseCount: loseCount,
    drawCount: drawCount,
    totalAmount: totalAmount,
  );
}

/// キー(店舗名 または 機種名)ごとにグループ化して集計する純粋関数。
Map<String, RecordStats> groupStatsBy(
  List<GameRecord> records,
  String Function(GameRecord) keyOf,
) {
  final grouped = <String, List<GameRecord>>{};
  for (final record in records) {
    grouped.putIfAbsent(keyOf(record), () => []).add(record);
  }
  return grouped.map((key, list) => MapEntry(key, calculateStats(list)));
}

/// 月(yyyy-MM)ごとに集計する純粋関数。キーの昇順(古い月→新しい月)で返す。
List<MapEntry<DateTime, RecordStats>> monthlyStats(List<GameRecord> records) {
  final grouped = <DateTime, List<GameRecord>>{};
  for (final record in records) {
    final month = DateTime(record.date.year, record.date.month);
    grouped.putIfAbsent(month, () => []).add(record);
  }
  final entries = grouped.entries
      .map((e) => MapEntry(e.key, calculateStats(e.value)))
      .toList()
    ..sort((a, b) => a.key.compareTo(b.key));
  return entries;
}

/// 勝敗を収支金額から判定する(プラス=勝ち、マイナス=負け、0=引き分け)。
GameResult resultFromAmount(int amount) {
  if (amount > 0) return GameResult.win;
  if (amount < 0) return GameResult.lose;
  return GameResult.draw;
}
