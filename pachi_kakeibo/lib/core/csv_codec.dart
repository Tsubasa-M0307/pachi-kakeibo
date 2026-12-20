import '../models/game_record.dart';
import '../models/machine.dart';
import '../models/machine_category.dart';
import '../models/store.dart';
import 'machine_text_parser.dart';
import 'utils/format.dart';

/// CSV の列見出し(書き出し・読み込み共通)
const csvHeader = ['日付', '店舗', '機種', '種別', '投資', '回収', '収支', '勝敗', 'メモ'];

/// CSV の1行分を、ID を持たない形で表したもの。
///
/// [date] が null の行は「店舗・機種の登録だけ」を表す
/// (記録のない店舗・機種もバックアップに残すため)。
class CsvRow {
  const CsvRow({
    required this.storeName,
    this.date,
    this.machineName,
    this.category,
    this.investment,
    this.payout,
    this.amount,
    this.memo = '',
  });

  final DateTime? date;
  final String storeName;
  final String? machineName;
  final MachineCategory? category;
  final int? investment;
  final int? payout;
  final int? amount;
  final String memo;

  bool get isRecord => date != null;
}

/// 読み込み結果(正しく読めた行と、読めなかった行の理由)
class CsvParseResult {
  const CsvParseResult(this.rows, this.errors);
  final List<CsvRow> rows;
  final List<String> errors;
}

/// 全データを CSV 文字列にする純粋関数。
///
/// 記録を日付の古い順に並べ、その後に「記録のない機種」「機種のない店舗」を
/// 日付の空欄の行として付け加える。Excel で文字化けしないよう先頭に BOM を付ける。
String exportCsv({
  required List<Store> stores,
  required List<Machine> machines,
  required List<GameRecord> records,
}) {
  final lines = <List<String>>[csvHeader];

  final sorted = [...records]..sort((a, b) {
      final c = a.date.compareTo(b.date);
      return c != 0 ? c : a.createdAt.compareTo(b.createdAt);
    });
  for (final r in sorted) {
    lines.add([
      _formatCsvDate(r.date),
      r.storeName,
      r.machineName,
      r.category.label,
      r.investment?.toString() ?? '',
      r.payout?.toString() ?? '',
      r.amount.toString(),
      r.result.label,
      r.memo,
    ]);
  }

  final storeNameById = {for (final s in stores) s.id: s.name};
  final usedMachineIds = records.map((r) => r.machineId).toSet();
  final storesWithMachines = <String>{};
  for (final m in machines) {
    storesWithMachines.add(m.storeId);
    if (usedMachineIds.contains(m.id)) continue;
    final storeName = storeNameById[m.storeId];
    if (storeName == null) continue;
    lines.add(['', storeName, m.name, m.category.label, '', '', '', '', '']);
  }
  final usedStoreIds = records.map((r) => r.storeId).toSet();
  for (final s in stores) {
    if (storesWithMachines.contains(s.id) || usedStoreIds.contains(s.id)) {
      continue;
    }
    lines.add(['', s.name, '', '', '', '', '', '', '']);
  }

  return '\uFEFF${lines.map((cols) => cols.map(_escape).join(',')).join('\r\n')}\r\n';
}

/// CSV 文字列を読み込む純粋関数。見出し行は列名で対応付けるので、
/// Excel で列の順番を入れ替えても読める。
CsvParseResult parseCsv(String text) {
  final table = _splitCsv(text.startsWith('\uFEFF') ? text.substring(1) : text);
  final rows = <CsvRow>[];
  final errors = <String>[];
  if (table.isEmpty) return const CsvParseResult([], ['ファイルが空です']);

  final header = table.first.map((h) => h.trim()).toList();
  final col = {for (final name in csvHeader) name: header.indexOf(name)};
  if (col['店舗']! < 0) {
    return const CsvParseResult(
      [],
      ['見出し行に「店舗」の列がありません。このアプリで書き出した CSV を選んでください'],
    );
  }
  String cell(List<String> cols, String name) {
    final i = col[name]!;
    return i >= 0 && i < cols.length ? cols[i].trim() : '';
  }

  for (var i = 1; i < table.length; i++) {
    final cols = table[i];
    final line = i + 1;
    if (cols.every((c) => c.trim().isEmpty)) continue;

    final storeName = cell(cols, '店舗');
    if (storeName.isEmpty) {
      errors.add('$line行目: 店舗が空です');
      continue;
    }
    final machineName = cell(cols, '機種');
    final categoryText = cell(cols, '種別');
    final category = MachineCategory.values
            .where((c) => c.label == categoryText)
            .firstOrNull ??
        (machineName.isEmpty ? null : guessCategory(machineName));
    final dateText = cell(cols, '日付');

    if (dateText.isEmpty) {
      rows.add(CsvRow(
        storeName: storeName,
        machineName: machineName.isEmpty ? null : machineName,
        category: category,
      ));
      continue;
    }

    final date = _parseCsvDate(dateText);
    if (date == null) {
      errors.add('$line行目: 日付「$dateText」を読み取れません');
      continue;
    }
    if (machineName.isEmpty) {
      errors.add('$line行目: 機種が空です');
      continue;
    }

    int? number(String name) {
      final t = cell(cols, name);
      return t.isEmpty ? null : parseAmount(t);
    }

    final investment = number('投資');
    final payout = number('回収');
    final amountText = cell(cols, '収支');
    var amount = amountText.isEmpty ? null : parseAmount(amountText);
    if (amountText.isNotEmpty && amount == null) {
      errors.add('$line行目: 収支「$amountText」を読み取れません');
      continue;
    }
    if (amount == null && (investment != null || payout != null)) {
      amount = (payout ?? 0) - (investment ?? 0);
    }
    if (amount == null) {
      errors.add('$line行目: 収支(または投資・回収)が空です');
      continue;
    }

    rows.add(CsvRow(
      date: date,
      storeName: storeName,
      machineName: machineName,
      category: category,
      investment: investment,
      payout: payout,
      amount: amount,
      memo: cell(cols, 'メモ'),
    ));
  }
  return CsvParseResult(rows, errors);
}

/// 同じ記録かどうかを判定するためのキー(読み込み時の重複スキップに使う)
String recordKey({
  required DateTime date,
  required String storeName,
  required String machineName,
  required int amount,
  int? investment,
  int? payout,
  required String memo,
}) =>
    [
      _formatCsvDate(date),
      storeName.trim(),
      machineName.trim(),
      amount,
      investment ?? '',
      payout ?? '',
      memo.trim(),
    ].join('\u0001');

String _formatCsvDate(DateTime d) =>
    '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';

/// 「2026/12/20」「2026-12-20」「2026/12/20(日)」「2026/12/20 0:00」を読む
DateTime? _parseCsvDate(String text) {
  final m = RegExp(r'^(\d{4})[/\-.年](\d{1,2})[/\-.月](\d{1,2})').firstMatch(text);
  if (m == null) return null;
  final y = int.parse(m[1]!), mo = int.parse(m[2]!), d = int.parse(m[3]!);
  final date = DateTime(y, mo, d);
  if (date.month != mo || date.day != d) return null; // 2月30日などを弾く
  return date;
}

String _escape(String value) {
  if (value.contains(RegExp('[",\r\n]'))) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

/// RFC 4180 形式の CSV を行・列に分ける(引用符内のカンマ・改行・"" に対応)
List<List<String>> _splitCsv(String text) {
  final table = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var inQuotes = false;
  var i = 0;

  void endField() {
    row.add(field.toString());
    field.clear();
  }

  void endRow() {
    endField();
    table.add(row);
    row = <String>[];
  }

  while (i < text.length) {
    final c = text[i];
    if (inQuotes) {
      if (c == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        field.write(c);
      }
    } else if (c == '"') {
      inQuotes = true;
    } else if (c == ',') {
      endField();
    } else if (c == '\r' || c == '\n') {
      endRow();
      if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
    } else {
      field.write(c);
    }
    i++;
  }
  if (field.isNotEmpty || row.isNotEmpty) endRow();
  return table;
}
