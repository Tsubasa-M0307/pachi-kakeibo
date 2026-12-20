import 'package:flutter_test/flutter_test.dart';
import 'package:pachi_kakeibo/core/machine_text_parser.dart';
import 'package:pachi_kakeibo/core/record_filter.dart';
import 'package:pachi_kakeibo/core/stats_calculator.dart';
import 'package:pachi_kakeibo/core/utils/format.dart';
import 'package:pachi_kakeibo/models/game_record.dart';
import 'package:pachi_kakeibo/models/game_result.dart';
import 'package:pachi_kakeibo/models/machine_category.dart';

GameRecord rec(DateTime date, int amount,
    {String store = 's1', String machine = 'm1', String name = '機種A'}) {
  return GameRecord(
    id: '$date$amount',
    date: date,
    storeId: store,
    storeName: '店$store',
    machineId: machine,
    machineName: name,
    category: MachineCategory.pachinko,
    amount: amount,
    result: resultFromAmount(amount),
    createdAt: date,
    updatedAt: date,
  );
}

void main() {
  group('parseMachineNames', () {
    test('記号・番号・台数を除去し、空行と重複を除外する', () {
      const text = '''
・e機種A
2. P機種B 12台
L機種C（4台）

e機種A
P 機種 D
''';
      expect(parseMachineNames(text), ['e機種A', 'P機種B', 'L機種C', 'P 機種 D']);
    });

    test('登録済みの名前は空白・大小文字を無視して除外する', () {
      expect(
        parseMachineNames('P機種B\nL機種C', existing: ['p 機種b']),
        ['L機種C'],
      );
    });
  });

  test('guessCategory', () {
    expect(guessCategory('e北斗'), MachineCategory.pachinko);
    expect(guessCategory('P海物語'), MachineCategory.pachinko);
    expect(guessCategory('Lからくり'), MachineCategory.slot);
    expect(guessCategory('スマスロ北斗'), MachineCategory.slot);
    expect(guessCategory('ジャグラー'), isNull);
  });

  test('parseAmount', () {
    expect(parseAmount('12,000'), 12000);
    expect(parseAmount('-5000円'), -5000);
    expect(parseAmount('＋３０００'), 3000);
    expect(parseAmount(''), isNull);
    expect(parseAmount('abc'), isNull);
  });

  test('formatYen', () {
    expect(formatYen(12345), '12,345円');
    expect(formatYen(12345, signed: true), '+12,345円');
    expect(formatYen(-500, signed: true), '-500円');
    expect(formatYen(0, signed: true), '0円');
  });

  test('calculateStats と groupStatsBy', () {
    final records = [
      rec(DateTime(2026, 12, 1), 10000, name: 'A'),
      rec(DateTime(2026, 12, 2), -5000, name: 'A'),
      rec(DateTime(2026, 12, 3), 0, name: 'B'),
      rec(DateTime(2026, 12, 4), -3000, name: 'B'),
    ];
    final s = calculateStats(records);
    expect(s.totalCount, 4);
    expect(s.winCount, 1);
    expect(s.loseCount, 2);
    expect(s.drawCount, 1);
    expect(s.totalAmount, 2000);
    expect(s.winRate, 0.25);

    final byName = groupStatsBy(records, (r) => r.machineName);
    expect(byName['A']!.winRate, 0.5);
    expect(byName['A']!.totalAmount, 5000);
    expect(byName['B']!.totalAmount, -3000);
  });

  test('monthlyStats は古い月から順に並ぶ', () {
    final m = monthlyStats([
      rec(DateTime(2026, 12, 1), 100),
      rec(DateTime(2026, 11, 5), -200),
      rec(DateTime(2026, 12, 9), 300),
    ]);
    expect(m.map((e) => e.key), [DateTime(2026, 11), DateTime(2026, 12)]);
    expect(m.last.value.totalAmount, 400);
  });

  test('resultFromAmount', () {
    expect(resultFromAmount(1), GameResult.win);
    expect(resultFromAmount(-1), GameResult.lose);
    expect(resultFromAmount(0), GameResult.draw);
  });

  test('RecordFilter は期間の終了日を含み、店舗・機種で絞り込める', () {
    final f = RecordFilter(from: DateTime(2026, 12, 1), to: DateTime(2026, 12, 31));
    expect(f.matches(rec(DateTime(2026, 12, 31, 23, 59), 1)), isTrue);
    expect(f.matches(rec(DateTime(2026, 12, 1), 1)), isTrue);
    expect(f.matches(rec(DateTime(2026, 11, 30), 1)), isFalse);
    expect(f.matches(rec(DateTime(2027, 1, 1), 1)), isFalse);

    const byStore = RecordFilter(storeId: 's2');
    expect(byStore.matches(rec(DateTime(2026), 1, store: 's2')), isTrue);
    expect(byStore.matches(rec(DateTime(2026), 1, store: 's1')), isFalse);
  });

  test('GameRecord の JSON 往復', () {
    final r = rec(DateTime(2026, 12, 20), -1500)
        .copyWith(investment: 3000, payout: 1500, memo: 'メモ');
    final back = GameRecord.fromJson(r.toJson());
    expect(back.toJson(), r.toJson());
  });
}
