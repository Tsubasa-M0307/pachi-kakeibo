import 'package:intl/intl.dart';

final _yen = NumberFormat('#,##0', 'ja_JP');

/// 金額を「12,345円」形式にする。[signed] が true ならプラスに「+」を付ける。
String formatYen(num amount, {bool signed = false}) {
  final rounded = amount.round();
  final body = '${_yen.format(rounded.abs())}円';
  if (rounded < 0) return '-$body';
  if (signed && rounded > 0) return '+$body';
  return body;
}

/// 日付を「2026/12/20(日)」形式にする。
String formatDate(DateTime date, {bool withWeekday = true}) {
  final base = '${date.year}/${date.month}/${date.day}';
  if (!withWeekday) return base;
  const weekdays = ['月', '火', '水', '木', '金', '土', '日'];
  return '$base(${weekdays[date.weekday - 1]})';
}

/// 時刻を切り捨てて日付だけにする。
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// 「12,000」「-5000」「+3,000」などを整数に変換する。不正ならnull。
int? parseAmount(String text) {
  final cleaned = text
      .replaceAll(RegExp(r'[,\s円]'), '')
      .replaceAll('−', '-')
      .replaceAll('ー', '-')
      .replaceAll('－', '-')
      .replaceAll(RegExp('[+＋]'), '');
  if (cleaned.isEmpty) return null;
  return int.tryParse(_toHalfWidth(cleaned));
}

String _toHalfWidth(String s) => s.replaceAllMapped(
      RegExp('[０-９]'),
      (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0xFEE0),
    );
