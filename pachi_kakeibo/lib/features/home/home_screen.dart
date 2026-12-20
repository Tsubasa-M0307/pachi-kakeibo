import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/stats_calculator.dart';
import '../../core/theme/amount_colors.dart';
import '../../core/utils/format.dart';
import '../../models/game_record.dart';
import '../../providers/record_providers.dart';
import '../backup/backup_screen.dart';
import '../machine_management/machine_management_screen.dart';
import '../record_input/record_input_screen.dart';
import '../records_table/records_table_screen.dart';
import '../stats/stats_screen.dart';
import '../store_management/store_management_screen.dart';

/// 画面遷移先の定義(ナビゲーションレール/ボトムバー共通)
class _Destination {
  const _Destination(this.icon, this.label, this.builder);
  final IconData icon;
  final String label;
  final Widget Function()? builder;
}

final _destinations = <_Destination>[
  const _Destination(Icons.home_outlined, 'ホーム', null),
  _Destination(Icons.table_chart_outlined, '収支表', () => const RecordsTableScreen()),
  _Destination(Icons.bar_chart, '集計', () => const StatsScreen()),
  _Destination(Icons.store_outlined, '店舗', () => const StoreManagementScreen()),
  _Destination(Icons.casino_outlined, '機種', () => const MachineManagementScreen()),
];

/// ホーム画面: 今月・通算の収支サマリーと最近の記録
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  void _navigate(BuildContext context, int index) {
    final builder = _destinations[index].builder;
    if (builder == null) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => builder()));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recordsAsync = ref.watch(allRecordsProvider);
    final isWide = MediaQuery.sizeOf(context).width >= 800;

    final body = recordsAsync.when(
      data: (records) => _HomeBody(records: records),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(child: Text('エラー: $error')),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('パチ・スロ収支表'),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.save_alt),
            label: const Text('バックアップ'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const BackupScreen()),
            ),
          ),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: 0,
                  onDestinationSelected: (i) => _navigate(context, i),
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final d in _destinations)
                      NavigationRailDestination(
                        icon: Icon(d.icon),
                        label: Text(d.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            )
          : body,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const RecordInputScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('収支を記録'),
      ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: 0,
              onDestinationSelected: (i) => _navigate(context, i),
              destinations: [
                for (final d in _destinations)
                  NavigationDestination(icon: Icon(d.icon), label: d.label),
              ],
            ),
    );
  }
}

class _HomeBody extends StatelessWidget {
  const _HomeBody({required this.records});
  final List<GameRecord> records;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final thisMonth = calculateStats(records
        .where((r) => r.date.year == now.year && r.date.month == now.month)
        .toList());
    final thisYear =
        calculateStats(records.where((r) => r.date.year == now.year).toList());
    final total = calculateStats(records);

    if (records.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: const [
          SizedBox(height: 40),
          Icon(Icons.receipt_long_outlined, size: 64),
          SizedBox(height: 16),
          Text(
            'まだ記録がありません',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18),
          ),
          SizedBox(height: 8),
          Text(
            '1. 「店舗」で通っている店舗を登録\n'
            '2. 店舗を選んで機種を登録(まとめて貼り付けもできます)\n'
            '3. 右下の「収支を記録」から結果を入力',
            textAlign: TextAlign.center,
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _SummaryCard(title: '${now.month}月の収支', stats: thisMonth),
            _SummaryCard(title: '${now.year}年の収支', stats: thisYear),
            _SummaryCard(title: '通算', stats: total),
          ],
        ),
        const SizedBox(height: 24),
        Text('最近の記録', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        for (final r in records.take(10))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${r.storeName} / ${r.machineName}'),
            subtitle: Text('${formatDate(r.date)}  ${r.result.label}'),
            trailing: Text(
              formatYen(r.amount, signed: true),
              style: TextStyle(
                color: amountColor(r.amount),
                fontWeight: FontWeight.bold,
              ),
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => RecordInputScreen(existing: r),
              ),
            ),
          ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.title, required this.stats});
  final String title;
  final RecordStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 240,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleSmall),
              const SizedBox(height: 6),
              Text(
                formatYen(stats.totalAmount, signed: true),
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: amountColor(stats.totalAmount),
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${stats.totalCount}回 / 勝率 ${(stats.winRate * 100).toStringAsFixed(1)}%',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
