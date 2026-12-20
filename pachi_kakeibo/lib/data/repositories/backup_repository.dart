import '../../core/csv_codec.dart';

/// 読み込みの結果(件数)
class ImportSummary {
  const ImportSummary({
    required this.addedRecords,
    required this.skippedRecords,
    required this.addedStores,
    required this.addedMachines,
  });

  /// 追加した記録の件数
  final int addedRecords;

  /// すでに同じ内容があったため追加しなかった記録の件数
  final int skippedRecords;
  final int addedStores;
  final int addedMachines;
}

/// バックアップ(CSV の書き出し・読み込み)の抽象インターフェース
abstract class BackupRepository {
  /// 全データを CSV 文字列にする
  String exportCsv();

  /// 読み込んだ行を取り込む。店舗・機種は名前で照合し、なければ作る。
  /// 同じ内容の記録はスキップする(同じファイルを2回読んでも二重にならない)。
  Future<ImportSummary> importRows(List<CsvRow> rows);
}
