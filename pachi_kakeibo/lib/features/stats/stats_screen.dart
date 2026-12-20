import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/stats_calculator.dart';
import '../../core/theme/amount_colors.dart';
import '../../core/utils/format.dart';
import '../../models/game_record.dart';
import '../../providers/record_providers.dart';
import '../common/record_filter_bar.dart';

/// 並び順
enum _SortKey {
  amount('収支'),
  winRate('勝率'),
  count('回数');

  const _SortKey(this.label);
  final String label;
}

/// 集計画面: 機種別・店舗別の勝率/収支と、月別の収支推移
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recordsAsync = ref.watch(filteredRecordsProvider);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('集計'),
          bottom: const TabBar(
            tabs: [Tab(text: '機種別'), Tab(text: '店舗別'), Tab(text: '月別')],
          ),
        ),
        body: Column(
          children: [
            const RecordFilterBar(showMachine: false),
            const Divider(height: 1),
            Expanded(
              child: recordsAsync.when(
                data: (records) {
                  if (records.isEmpty) {
                    return const Center(child: Text('集計対象の収支記録がありません'));
                  }
                  return TabBarView(
                    children: [
                      _RankingView(
                        records: records,
                        keyOf: (r) => r.machineName,
                        subtitleOf: (r) => r.category.label,
                      ),
                      _RankingView(
                        records: records,
                        keyOf: (r) => r.storeName,
                      ),
                      _MonthlyView(records: records),
                    ],
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stack) => Center(child: Text('エラー: $error')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 機種別・店舗別の成績ランキング
class _RankingView extends StatefulWidget {
  const _RankingView({
    required this.records,
    required this.keyOf,
    this.subtitleOf,
  });

  final List<GameRecord> records;
  final String Function(GameRecord) keyOf;
  final String Function(GameRecord)? subtitleOf;

  @override
  State<_RankingView> createState() => _RankingViewState();
}

class _RankingViewState extends State<_RankingView> {
  _SortKey _sort = _SortKey.amount;

  @override
  Widget build(BuildContext context) {
    final grouped = groupStatsBy(widget.records, widget.keyOf);
    final subtitles = <String, String>{
      if (widget.subtitleOf != null)
        for (final r in widget.records) widget.keyOf(r): widget.subtitleOf!(r),
    };
    final entries = grouped.entries.toList()
      ..sort((a, b) {
        final x = a.value, y = b.value;
        final c = switch (_sort) {
          _SortKey.amount => y.totalAmount.compareTo(x.totalAmount),
          _SortKey.winRate => y.winRate.compareTo(x.winRate),
          _SortKey.count => y.totalCount.compareTo(x.totalCount),
        };
        return c != 0 ? c : y.totalCount.compareTo(x.totalCount);
      });
    final maxAbs = entries.fold<int>(
        1, (m, e) => math.max(m, e.value.totalAmount.abs()));
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Text('${entries.length}件', style: theme.textTheme.titleSmall),
            const Spacer(),
            const Text('並び順 '),
            SegmentedButton<_SortKey>(
              showSelectedIcon: false,
              segments: [
                for (final k in _SortKey.values)
                  ButtonSegment(value: k, label: Text(k.label)),
              ],
              selected: {_sort},
              onSelectionChanged: (s) => setState(() => _sort = s.first),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final (i, entry) in entries.indexed)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 32,
                        child: Text('${i + 1}', style: theme.textTheme.titleMedium),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(entry.key, style: theme.textTheme.titleMedium),
                            if (subtitles[entry.key] != null)
                              Text(subtitles[entry.key]!,
                                  style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ),
                      Text(
                        formatYen(entry.value.totalAmount, signed: true),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: amountColor(entry.value.totalAmount),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(left: 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _AmountBar(value: entry.value.totalAmount, maxAbs: maxAbs),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 16,
                          children: [
                            Text(
                              '勝率 ${(entry.value.winRate * 100).toStringAsFixed(1)}%',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            Text('${entry.value.totalCount}回 '
                                '(${entry.value.winCount}勝${entry.value.loseCount}敗'
                                '${entry.value.drawCount}分)'),
                            Text('平均 ${formatYen(entry.value.averageAmount, signed: true)}'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// 中央0のプラス/マイナス横棒
class _AmountBar extends StatelessWidget {
  const _AmountBar({required this.value, required this.maxAbs});
  final int value;
  final int maxAbs;

  @override
  Widget build(BuildContext context) {
    final ratio = (value.abs() / maxAbs).clamp(0.0, 1.0);
    final color = amountColor(value) ?? Colors.grey;
    Widget half(bool active) => Expanded(
          child: Align(
            alignment: value < 0 ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: active ? ratio : 0,
              child: Container(height: 8, color: color),
            ),
          ),
        );
    return SizedBox(
      height: 8,
      child: Row(
        children: [
          half(value < 0),
          Container(width: 1, color: Theme.of(context).dividerColor),
          half(value > 0),
        ],
      ),
    );
  }
}

/// 月別の収支推移
class _MonthlyView extends StatelessWidget {
  const _MonthlyView({required this.records});
  final List<GameRecord> records;

  @override
  Widget build(BuildContext context) {
    final months = monthlyStats(records);
    final theme = Theme.of(context);
    final maxAbs = months.fold<int>(
        1, (m, e) => math.max(m, e.value.totalAmount.abs()));
    // 軸の上下端を目盛り間隔の倍数にそろえ、端のラベルが重ならないようにする
    final interval = _niceInterval(maxAbs);
    final axisMax = (maxAbs * 1.1 / interval).ceil() * interval;
    var cumulative = 0;
    final cumulativeByMonth = [
      for (final m in months) cumulative += m.value.totalAmount,
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('月別収支', style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        SizedBox(
          height: 240,
          child: BarChart(
            BarChartData(
              maxY: axisMax,
              minY: -axisMax,
              alignment: BarChartAlignment.spaceAround,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: interval,
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                    '${months[group.x].key.month}月\n'
                    '${formatYen(rod.toY, signed: true)}',
                    const TextStyle(color: Colors.white),
                  ),
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 56,
                    interval: interval,
                    getTitlesWidget: (v, meta) => Text(
                      v == 0
                          ? '0'
                          : v.abs() >= 10000
                              ? '${(v / 10000).toStringAsFixed(v % 10000 == 0 ? 0 : 1)}万'
                              : formatYen(v),
                      style: const TextStyle(fontSize: 10),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (v, meta) {
                      final i = v.toInt();
                      if (i < 0 || i >= months.length) {
                        return const SizedBox.shrink();
                      }
                      final d = months[i].key;
                      final label = d.month == 1 || i == 0
                          ? '${d.year % 100}/${d.month}'
                          : '${d.month}月';
                      return Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(label, style: const TextStyle(fontSize: 10)),
                      );
                    },
                  ),
                ),
              ),
              barGroups: [
                for (final (i, m) in months.indexed)
                  BarChartGroupData(x: i, barRods: [
                    BarChartRodData(
                      toY: m.value.totalAmount.toDouble(),
                      color: amountColor(m.value.totalAmount) ?? Colors.grey,
                      width: 16,
                      borderRadius: BorderRadius.zero,
                    ),
                  ]),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        DataTable(
          columnSpacing: 16,
          columns: const [
            DataColumn(label: Text('月')),
            DataColumn(label: Text('収支'), numeric: true),
            DataColumn(label: Text('勝率'), numeric: true),
            DataColumn(label: Text('回数'), numeric: true),
            DataColumn(label: Text('累計'), numeric: true),
          ],
          rows: [
            for (final (i, m) in months.indexed.toList().reversed)
              DataRow(cells: [
                DataCell(Text('${m.key.year}/${m.key.month}')),
                DataCell(Text(
                  formatYen(m.value.totalAmount, signed: true),
                  style: TextStyle(
                    color: amountColor(m.value.totalAmount),
                    fontWeight: FontWeight.bold,
                  ),
                )),
                DataCell(Text('${(m.value.winRate * 100).toStringAsFixed(0)}%')),
                DataCell(Text('${m.value.totalCount}')),
                DataCell(Text(
                  formatYen(cumulativeByMonth[i], signed: true),
                  style: TextStyle(color: amountColor(cumulativeByMonth[i])),
                )),
              ]),
          ],
        ),
      ],
    );
  }

  /// 目盛り間隔を 1/2/5 × 10^n で決める
  static double _niceInterval(int maxAbs) {
    final raw = maxAbs / 2;
    final exp = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    for (final m in [1, 2, 5, 10]) {
      if (raw <= m * exp) return m * exp;
    }
    return 10 * exp;
  }
}
