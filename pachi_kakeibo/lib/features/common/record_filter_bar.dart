import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/format.dart';
import '../../providers/machine_providers.dart';
import '../../providers/record_providers.dart';
import '../../providers/store_providers.dart';

/// 期間・店舗・機種の絞り込みバー(収支表・集計画面で共通、条件も共有)
class RecordFilterBar extends ConsumerWidget {
  const RecordFilterBar({super.key, this.showMachine = true});

  final bool showMachine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(recordFilterProvider);
    final notifier = ref.read(recordFilterProvider.notifier);
    final stores = ref.watch(storesProvider).valueOrNull ?? const [];
    final storeId = filter.storeId;
    final machines = storeId == null
        ? const []
        : ref.watch(machinesProvider(storeId)).valueOrNull ?? const [];

    final now = DateTime.now();
    final presets = <String, (DateTime, DateTime)>{
      '今月': (DateTime(now.year, now.month), DateTime(now.year, now.month + 1, 0)),
      '先月': (DateTime(now.year, now.month - 1), DateTime(now.year, now.month, 0)),
      '今年': (DateTime(now.year), DateTime(now.year, 12, 31)),
    };
    String? activePreset;
    presets.forEach((label, range) {
      if (filter.from == range.$1 && filter.to == range.$2) activePreset = label;
    });

    Future<void> pickRange() async {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
        initialDateRange: filter.from != null && filter.to != null
            ? DateTimeRange(start: filter.from!, end: filter.to!)
            : null,
      );
      if (picked != null) {
        notifier.state = filter.copyWith(
          from: dateOnly(picked.start),
          to: dateOnly(picked.end),
        );
      }
    }

    final customLabel = filter.from != null && activePreset == null
        ? '${formatDate(filter.from!, withWeekday: false)}〜'
            '${filter.to == null ? '' : formatDate(filter.to!, withWeekday: false)}'
        : '期間指定';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ChoiceChip(
            label: const Text('全期間'),
            selected: filter.from == null && filter.to == null,
            onSelected: (_) =>
                notifier.state = filter.copyWith(clearPeriod: true),
          ),
          for (final entry in presets.entries)
            ChoiceChip(
              label: Text(entry.key),
              selected: activePreset == entry.key,
              onSelected: (_) => notifier.state =
                  filter.copyWith(from: entry.value.$1, to: entry.value.$2),
            ),
          ChoiceChip(
            avatar: const Icon(Icons.date_range, size: 18),
            label: Text(customLabel),
            selected: filter.from != null && activePreset == null,
            onSelected: (_) => pickRange(),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 200,
            child: DropdownButtonFormField<String?>(
              key: ValueKey('fs-$storeId-${stores.length}'),
              decoration: const InputDecoration(
                labelText: '店舗',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              isExpanded: true,
              initialValue:
                  stores.any((s) => s.id == storeId) ? storeId : null,
              items: [
                const DropdownMenuItem(value: null, child: Text('すべて')),
                for (final s in stores)
                  DropdownMenuItem(value: s.id, child: Text(s.name)),
              ],
              onChanged: (id) => notifier.state = filter.copyWith(
                storeId: id,
                clearStore: id == null,
                clearMachine: true,
              ),
            ),
          ),
          if (showMachine && storeId != null)
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<String?>(
                key: ValueKey('fm-$storeId-${filter.machineId}-${machines.length}'),
                decoration: const InputDecoration(
                  labelText: '機種',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                isExpanded: true,
                initialValue: machines.any((m) => m.id == filter.machineId)
                    ? filter.machineId
                    : null,
                items: [
                  const DropdownMenuItem(value: null, child: Text('すべて')),
                  for (final m in machines)
                    DropdownMenuItem(value: m.id, child: Text(m.name)),
                ],
                onChanged: (id) => notifier.state = filter.copyWith(
                  machineId: id,
                  clearMachine: id == null,
                ),
              ),
            ),
          if (!filter.isEmpty)
            TextButton(
              onPressed: () => notifier.state = const RecordFilter(),
              child: const Text('クリア'),
            ),
        ],
      ),
    );
  }
}
