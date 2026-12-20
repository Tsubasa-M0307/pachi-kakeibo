import '../models/machine_category.dart';

/// 貼り付けられたテキストから機種名の一覧を取り出す純粋関数。
///
/// ブラウザで見た機種一覧などをコピーして貼り付ける想定で、
/// - 1行1機種
/// - 行頭の「・」「-」「1.」などの記号・番号を除去
/// - 行末の「4台」「(4台)」などの台数表記を除去
/// - 空行・重複・[existing] に含まれる名前は除外
List<String> parseMachineNames(
  String text, {
  Iterable<String> existing = const [],
}) {
  final seen = existing.map(_normalizeKey).toSet();
  final result = <String>[];
  for (final rawLine in text.split(RegExp(r'\r?\n'))) {
    var line = rawLine.trim();
    line = line.replaceFirst(RegExp(r'^([・\-*•●■◆□○]|\d+[.)．、])\s*'), '');
    line = line.replaceFirst(RegExp(r'\s*[(（]?\s*\d+\s*台\s*[)）]?$'), '');
    line = line.trim();
    if (line.isEmpty) continue;
    final key = _normalizeKey(line);
    if (seen.add(key)) result.add(line);
  }
  return result;
}

/// 機種名の先頭表記からパチンコ/スロットを推定する。判定できなければnull。
///
/// 例: 「L ○○」「スマスロ○○」「パチスロ○○」「S○○」→ スロット、
///     「P○○」「e○○」「CR○○」「PA○○」→ パチンコ
MachineCategory? guessCategory(String name) {
  final n = name.trim();
  if (RegExp(r'^(L|Ｌ|S|Ｓ|スマスロ|パチスロ|スロット)').hasMatch(n)) {
    return MachineCategory.slot;
  }
  if (RegExp(r'^(P|Ｐ|e|ｅ|CR|ＣＲ|PA|ぱちんこ|パチンコ)').hasMatch(n)) {
    return MachineCategory.pachinko;
  }
  return null;
}

String _normalizeKey(String s) => s.replaceAll(RegExp(r'\s+'), '').toLowerCase();
