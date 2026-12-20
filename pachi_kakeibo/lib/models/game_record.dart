import 'machine_category.dart';
import 'game_result.dart';

/// 収支記録モデル(店舗名・機種名は非正規化して保持する)
class GameRecord {
  final String id;

  /// 遊技日(時刻は持たず 0:00 に正規化して保持する)
  final DateTime date;
  final String storeId;
  final String storeName;
  final String machineId;
  final String machineName;
  final MachineCategory category;

  /// 投資額(円)。未入力ならnull。
  final int? investment;

  /// 回収額(円)。未入力ならnull。
  final int? payout;

  /// 収支金額(円)。正負を許容する。投資・回収が両方あれば 回収 − 投資。
  final int amount;
  final GameResult result;
  final String memo;
  final DateTime createdAt;
  final DateTime updatedAt;

  const GameRecord({
    required this.id,
    required this.date,
    required this.storeId,
    required this.storeName,
    required this.machineId,
    required this.machineName,
    required this.category,
    this.investment,
    this.payout,
    required this.amount,
    required this.result,
    this.memo = '',
    required this.createdAt,
    required this.updatedAt,
  });

  GameRecord copyWith({
    String? id,
    DateTime? date,
    String? storeId,
    String? storeName,
    String? machineId,
    String? machineName,
    MachineCategory? category,
    int? investment,
    int? payout,
    int? amount,
    GameResult? result,
    String? memo,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return GameRecord(
      id: id ?? this.id,
      date: date ?? this.date,
      storeId: storeId ?? this.storeId,
      storeName: storeName ?? this.storeName,
      machineId: machineId ?? this.machineId,
      machineName: machineName ?? this.machineName,
      category: category ?? this.category,
      investment: investment ?? this.investment,
      payout: payout ?? this.payout,
      amount: amount ?? this.amount,
      result: result ?? this.result,
      memo: memo ?? this.memo,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Firestore 用(backend_firebase/ の実装が使用)
  Map<String, dynamic> toMap() {
    return {
      'date': date,
      'storeId': storeId,
      'storeName': storeName,
      'machineId': machineId,
      'machineName': machineName,
      'category': category.name,
      'investment': investment,
      'payout': payout,
      'amount': amount,
      'result': result.name,
      'memo': memo,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }

  /// 端末内保存用のJSON表現
  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'storeId': storeId,
        'storeName': storeName,
        'machineId': machineId,
        'machineName': machineName,
        'category': category.name,
        'investment': investment,
        'payout': payout,
        'amount': amount,
        'result': result.name,
        'memo': memo,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory GameRecord.fromJson(Map<String, dynamic> json) => GameRecord(
        id: json['id'] as String,
        date: DateTime.parse(json['date'] as String),
        storeId: json['storeId'] as String,
        storeName: json['storeName'] as String,
        machineId: json['machineId'] as String,
        machineName: json['machineName'] as String,
        category: MachineCategory.fromName(json['category'] as String),
        investment: json['investment'] as int?,
        payout: json['payout'] as int?,
        amount: json['amount'] as int,
        result: GameResult.fromName(json['result'] as String),
        memo: json['memo'] as String? ?? '',
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );
}
