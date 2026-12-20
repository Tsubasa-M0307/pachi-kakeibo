import 'package:flutter_test/flutter_test.dart';
import 'package:pachi_kakeibo/core/csv_codec.dart';
import 'package:pachi_kakeibo/core/stats_calculator.dart';
import 'package:pachi_kakeibo/data/local/local_backup_repository.dart';
import 'package:pachi_kakeibo/data/local/local_database.dart';
import 'package:pachi_kakeibo/data/local/local_repositories.dart';
import 'package:pachi_kakeibo/models/game_record.dart';
import 'package:pachi_kakeibo/models/machine_category.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// テスト用に店舗2・機種3(うち1つは記録なし)・記録2件を入れたDBを作る
Future<LocalDatabase> seededDb() async {
  final db = LocalDatabase(await SharedPreferences.getInstance());
  final stores = LocalStoreRepository(db);
  final machines = LocalMachineRepository(db);
  final records = LocalRecordRepository(db);

  final a = await stores.addStore('A店');
  await stores.addStore('機種なし店');
  final [ma, mb, _] = await machines.addMachines(a.id, [
    ('e機種A', MachineCategory.pachinko),
    ('L機種B', MachineCategory.slot),
    ('記録なし機種', MachineCategory.slot),
  ]);
  final now = DateTime.now();
  await records.addRecord(GameRecord(
    id: '',
    date: DateTime(2026, 12, 1),
    storeId: a.id,
    storeName: a.name,
    machineId: ma.id,
    machineName: ma.name,
    category: ma.category,
    investment: 20000,
    payout: 35000,
    amount: 15000,
    result: resultFromAmount(15000),
    memo: '朝一, "イベント"\n2行目',
    createdAt: now,
    updatedAt: now,
  ));
  await records.addRecord(GameRecord(
    id: '',
    date: DateTime(2026, 12, 5),
    storeId: a.id,
    storeName: a.name,
    machineId: mb.id,
    machineName: mb.name,
    category: mb.category,
    amount: -8000,
    result: resultFromAmount(-8000),
    createdAt: now,
    updatedAt: now,
  ));
  return db;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('書き出したCSVを空のDBに読み込むと、店舗・機種・記録が元どおりになる', () async {
    final source = await seededDb();
    final text = LocalBackupRepository(source).exportCsv();
    expect(text.startsWith('\uFEFF日付,店舗,機種'), isTrue);

    SharedPreferences.setMockInitialValues({});
    final target = LocalDatabase(await SharedPreferences.getInstance());
    final parsed = parseCsv(text);
    expect(parsed.errors, isEmpty);
    final summary = await LocalBackupRepository(target).importRows(parsed.rows);

    expect(summary.addedRecords, 2);
    expect(summary.addedStores, 2);
    expect(summary.addedMachines, 3);
    expect(target.stores.map((s) => s.name).toSet(), {'A店', '機種なし店'});
    expect(
      {for (final m in target.machines) m.name: m.category},
      {
        'e機種A': MachineCategory.pachinko,
        'L機種B': MachineCategory.slot,
        '記録なし機種': MachineCategory.slot,
      },
    );
    final first = target.records.firstWhere((r) => r.machineName == 'e機種A');
    expect(first.date, DateTime(2026, 12, 1));
    expect(first.investment, 20000);
    expect(first.payout, 35000);
    expect(first.amount, 15000);
    expect(first.memo, '朝一, "イベント"\n2行目');
    final second = target.records.firstWhere((r) => r.machineName == 'L機種B');
    expect(second.investment, isNull);
    expect(second.amount, -8000);
  });

  test('同じCSVを2回読み込んでも記録は二重にならない', () async {
    final db = await seededDb();
    final backup = LocalBackupRepository(db);
    final summary = await backup.importRows(parseCsv(backup.exportCsv()).rows);
    expect(summary.addedRecords, 0);
    expect(summary.skippedRecords, 2);
    expect(summary.addedStores, 0);
    expect(summary.addedMachines, 0);
    expect(db.records, hasLength(2));
  });

  test('Excelで編集したCSV(列の入れ替え・日付形式・カンマ付き金額)も読める', () {
    const text = '店舗,日付,機種,収支,メモ\r\n'
        'B店,2026-11-03,スマスロ機種,"-12,000",\r\n'
        'B店,2026/11/4(水),P機種,5000,メモ\r\n';
    final parsed = parseCsv(text);
    expect(parsed.errors, isEmpty);
    expect(parsed.rows, hasLength(2));
    expect(parsed.rows[0].date, DateTime(2026, 11, 3));
    expect(parsed.rows[0].amount, -12000);
    expect(parsed.rows[0].category, MachineCategory.slot); // 機種名から推定
    expect(parsed.rows[1].date, DateTime(2026, 11, 4));
    expect(parsed.rows[1].category, MachineCategory.pachinko);
  });

  test('投資・回収だけの行は収支を計算し、読めない行は行番号つきで知らせる', () {
    const text = '日付,店舗,機種,種別,投資,回収,収支,勝敗,メモ\n'
        '2026/12/01,A店,e機種A,パチンコ,10000,4000,,,\n'
        '2026/02/30,A店,e機種A,パチンコ,,,100,,\n'
        '2026/12/02,,e機種A,パチンコ,,,100,,\n'
        '2026/12/03,A店,e機種A,パチンコ,,,,,\n'
        '2026/12/04,A店,,パチンコ,,,100,,\n'
        '\n';
    final parsed = parseCsv(text);
    expect(parsed.rows.single.amount, -6000);
    expect(parsed.errors, [
      '3行目: 日付「2026/02/30」を読み取れません',
      '4行目: 店舗が空です',
      '5行目: 収支(または投資・回収)が空です',
      '6行目: 機種が空です',
    ]);
  });

  test('このアプリのCSVでないファイルは分かりやすく断る', () {
    final parsed = parseCsv('name,price\napple,100\n');
    expect(parsed.rows, isEmpty);
    expect(parsed.errors.single, contains('「店舗」の列がありません'));
  });
}
