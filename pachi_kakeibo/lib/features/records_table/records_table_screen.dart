import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/stats_calculator.dart';
import '../../core/theme/amount_colors.dart';
import '../../core/utils/format.dart';
import '../../models/game_record.dart';
import '../../providers/record_providers.dart';
import '../common/record_filter_bar.dart';
import '../record_input/record_input_screen.dart';

/// 収支表画面: 期間・店舗・機種で絞り込んだ収支記録の一覧。行タップで編集。
class RecordsTableScreen extends ConsumerWidget {
  const RecordsTableScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recordsAsync = ref.watch(filteredRecordsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('収支表')),
      body: Column(
        children: [
          const RecordFilterBar(),
          const Divider(height: 1),
          Expanded(
            child: recordsAsync.when(
              data: (records) {
                if (records.isEmpty) {
                  return const Center(child: Text('該当する収支記録がありません'));
                }
                return Column(
                  children: [
                    Expanded(child: _RecordsTable(records: records)),
                    _SummaryFooter(records: records),
                  ],
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Center(child: Text('エラー: $error')),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: '収支を記録',
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const RecordInputScreen()),
        ),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _RecordsTable extends StatelessWidget {
  const _RecordsTable({required this.records});
  final List<GameRecord> records;

  @override
  Widget build(BuildContext context) {
    String yenOrDash(int? v) => v == null ? '—' : formatYen(v);

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 88),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          showCheckboxColumn: false,
          columnSpacing: 20,
          columns: const [
            DataColumn(label: Text('日付')),
            DataColumn(label: Text('店舗')),
            DataColumn(label: Text('機種')),
            DataColumn(label: Text('投資'), numeric: true),
            DataColumn(label: Text('回収'), numeric: true),
            DataColumn(label: Text('収支'), numeric: true),
            DataColumn(label: Text('勝敗')),
            DataColumn(label: Text('メモ')),
          ],
          rows: [
            for (final r in records)
              DataRow(
                onSelectChanged: (_) => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RecordInputScreen(existing: r),
                  ),
                ),
                cells: [
                  DataCell(Text(formatDate(r.date))),
                  DataCell(Text(r.storeName)),
                  DataCell(Text('${r.machineName}\n${r.category.label}',
                      style: const TextStyle(height: 1.3))),
                  DataCell(Text(yenOrDash(r.investment))),
                  DataCell(Text(yenOrDash(r.payout))),
                  DataCell(Text(
                    formatYen(r.amount, signed: true),
                    style: TextStyle(
                      color: amountColor(r.amount),
                      fontWeight: FontWeight.bold,
                    ),
                  )),
                  DataCell(Text(r.result.label)),
                  DataCell(ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 240),
                    child: Text(r.memo, overflow: TextOverflow.ellipsis),
                  )),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _SummaryFooter extends StatelessWidget {
  const _SummaryFooter({required this.records});
  final List<GameRecord> records;

  @override
  Widget build(BuildContext context) {
    final stats = calculateStats(records);
    final invest = records.fold<int>(0, (s, r) => s + (r.investment ?? 0));
    final payout = records.fold<int>(0, (s, r) => s + (r.payout ?? 0));
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: theme.colorScheme.surfaceContainerHighest,
      child: Wrap(
        spacing: 24,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text.rich(TextSpan(children: [
            const TextSpan(text: '合計 '),
            TextSpan(
              text: formatYen(stats.totalAmount, signed: true),
              style: theme.textTheme.titleLarge?.copyWith(
                color: amountColor(stats.totalAmount),
                fontWeight: FontWeight.bold,
              ),
            ),
          ])),
          Text('${stats.totalCount}回 '
              '(${stats.winCount}勝${stats.loseCount}敗${stats.drawCount}分)'),
          Text('勝率 ${(stats.winRate * 100).toStringAsFixed(1)}%'),
          Text('平均 ${formatYen(stats.averageAmount, signed: true)}'),
          if (invest > 0 || payout > 0)
            Text('投資 ${formatYen(invest)} / 回収 ${formatYen(payout)}'),
        ],
      ),
    );
  }
}
