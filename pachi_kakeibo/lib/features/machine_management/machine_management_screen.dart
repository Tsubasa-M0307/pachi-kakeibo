import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/machine_text_parser.dart';
import '../../core/pworld_link.dart';
import '../../models/machine.dart';
import '../../models/machine_category.dart';
import '../../providers/machine_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/store_providers.dart';

/// 機種管理画面: 店舗を選択し、その店舗に設置されている機種を管理する
class MachineManagementScreen extends ConsumerStatefulWidget {
  const MachineManagementScreen({super.key, this.initialStoreId});

  final String? initialStoreId;

  @override
  ConsumerState<MachineManagementScreen> createState() =>
      _MachineManagementScreenState();
}

class _MachineManagementScreenState
    extends ConsumerState<MachineManagementScreen> {
  late String? _storeId = widget.initialStoreId;

  Future<void> _addOrEdit({Machine? existing}) async {
    final storeId = _storeId;
    if (storeId == null) return;
    final saved = await showDialog<(String, MachineCategory)>(
      context: context,
      builder: (_) => MachineDialog(existing: existing),
    );
    if (saved == null) return;
    final (name, category) = saved;
    final repo = ref.read(machineRepositoryProvider);
    if (existing == null) {
      await repo.addMachine(storeId, name, category);
    } else {
      await repo.updateMachine(storeId, existing.id, name, category);
    }
  }

  Future<void> _bulkAdd(List<Machine> current) async {
    final storeId = _storeId;
    if (storeId == null) return;
    final items = await showDialog<List<(String, MachineCategory)>>(
      context: context,
      builder: (_) =>
          _BulkAddDialog(existingNames: current.map((m) => m.name).toList()),
    );
    if (items == null || items.isEmpty) return;
    await ref.read(machineRepositoryProvider).addMachines(storeId, items);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${items.length}機種を登録しました')),
    );
  }

  Future<void> _confirmDelete(Machine machine) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('機種を削除しますか?'),
        content: Text(
          '「${machine.name}」を削除します。\n'
          '過去の収支記録は機種名を保持したまま残ります。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('削除する'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref
        .read(machineRepositoryProvider)
        .deleteMachine(machine.storeId, machine.id);
  }

  @override
  Widget build(BuildContext context) {
    final storesAsync = ref.watch(storesProvider);
    final storeId = _storeId;
    final machinesAsync =
        storeId == null ? null : ref.watch(machinesProvider(storeId));
    final machines = machinesAsync?.valueOrNull ?? const <Machine>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('機種管理'),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.open_in_new),
            label: const Text('P-WORLD'),
            onPressed: openPWorld,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: storesAsync.when(
              data: (stores) {
                if (stores.isEmpty) {
                  return const Text('先に「店舗」画面で店舗を登録してください');
                }
                final validId =
                    stores.any((s) => s.id == storeId) ? storeId : null;
                return DropdownButtonFormField<String>(
                  key: ValueKey('store-$validId'),
                  decoration: const InputDecoration(
                    labelText: '店舗を選択',
                    border: OutlineInputBorder(),
                  ),
                  initialValue: validId,
                  isExpanded: true,
                  items: [
                    for (final s in stores)
                      DropdownMenuItem(value: s.id, child: Text(s.name)),
                  ],
                  onChanged: (id) => setState(() => _storeId = id),
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (error, stack) => Text('エラー: $error'),
            ),
          ),
          if (storeId != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Text('${machines.length}機種'),
                  const Spacer(),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.playlist_add),
                    label: const Text('まとめて登録'),
                    onPressed: () => _bulkAdd(machines),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: machinesAsync == null
                ? const Center(child: Text('店舗を選択してください'))
                : machinesAsync.when(
                    data: (machines) {
                      if (machines.isEmpty) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              '登録済みの機種はまだありません。\n'
                              '「まとめて登録」なら、機種名を1行に1つずつ貼り付けて一度に登録できます。',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        );
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.only(bottom: 88),
                        itemCount: machines.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final machine = machines[index];
                          return ListTile(
                            leading: Icon(
                              machine.category == MachineCategory.slot
                                  ? Icons.casino_outlined
                                  : Icons.circle_outlined,
                            ),
                            title: Text(machine.name),
                            subtitle: Text(machine.category.label),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit),
                                  tooltip: '編集',
                                  onPressed: () =>
                                      _addOrEdit(existing: machine),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  tooltip: '削除',
                                  onPressed: () => _confirmDelete(machine),
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (error, stack) =>
                        Center(child: Text('エラー: $error')),
                  ),
          ),
        ],
      ),
      floatingActionButton: storeId == null
          ? null
          : FloatingActionButton(
              tooltip: '機種を登録',
              onPressed: () => _addOrEdit(),
              child: const Icon(Icons.add),
            ),
    );
  }
}

/// 機種の新規登録/編集ダイアログ(1件ずつ)。(機種名, 種別) を返す。
class MachineDialog extends StatefulWidget {
  const MachineDialog({super.key, this.existing});
  final Machine? existing;

  @override
  State<MachineDialog> createState() => _MachineDialogState();
}

class _MachineDialogState extends State<MachineDialog> {
  late final _nameController =
      TextEditingController(text: widget.existing?.name ?? '');
  late MachineCategory _category =
      widget.existing?.category ?? MachineCategory.pachinko;
  late bool _categoryTouched = widget.existing != null;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(context, (name, _category));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? '機種を登録' : '機種を編集'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: '機種名'),
            autofocus: true,
            onChanged: (name) {
              // 種別を手で選ぶまでは、機種名の頭文字(P/e/L/S等)から自動で切り替える
              if (_categoryTouched) return;
              final guessed = guessCategory(name);
              if (guessed != null && guessed != _category) {
                setState(() => _category = guessed);
              }
            },
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 16),
          SegmentedButton<MachineCategory>(
            segments: [
              for (final c in MachineCategory.values)
                ButtonSegment(value: c, label: Text(c.label)),
            ],
            selected: {_category},
            onSelectionChanged: (s) => setState(() {
              _category = s.first;
              _categoryTouched = true;
            }),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('キャンセル'),
        ),
        FilledButton(onPressed: _submit, child: const Text('保存')),
      ],
    );
  }
}

/// 機種名を貼り付けてまとめて登録するダイアログ
class _BulkAddDialog extends StatefulWidget {
  const _BulkAddDialog({required this.existingNames});
  final List<String> existingNames;

  @override
  State<_BulkAddDialog> createState() => _BulkAddDialogState();
}

class _BulkAddDialogState extends State<_BulkAddDialog> {
  final _controller = TextEditingController();
  MachineCategory _defaultCategory = MachineCategory.pachinko;
  bool _autoDetect = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<(String, MachineCategory)> get _items => [
        for (final name in parseMachineNames(
          _controller.text,
          existing: widget.existingNames,
        ))
          (
            name,
            (_autoDetect ? guessCategory(name) : null) ?? _defaultCategory,
          ),
      ];

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final slotCount =
        items.where((e) => e.$2 == MachineCategory.slot).length;

    return AlertDialog(
      title: const Text('機種をまとめて登録'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '機種名を1行に1つずつ入力・貼り付けしてください。\n'
                '行頭の「・」や番号、行末の「○台」は自動で取り除きます。'
                '登録済みの機種と重複する行は無視します。',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _controller,
                minLines: 8,
                maxLines: 14,
                autofocus: true,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'e○○○○\nP○○○○ 12台\nL○○○○\nスマスロ○○○○',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _autoDetect,
                onChanged: (v) => setState(() => _autoDetect = v ?? true),
                title: const Text('機種名の頭文字から種別を自動判定'),
                subtitle:
                    const Text('P・e・CR → パチンコ / L・S・スマスロ → スロット'),
              ),
              Row(
                children: [
                  Text(_autoDetect ? '判定できない機種:' : '種別:'),
                  const SizedBox(width: 8),
                  SegmentedButton<MachineCategory>(
                    segments: [
                      for (final c in MachineCategory.values)
                        ButtonSegment(value: c, label: Text(c.label)),
                    ],
                    selected: {_defaultCategory},
                    onSelectionChanged: (s) =>
                        setState(() => _defaultCategory = s.first),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                items.isEmpty
                    ? '登録対象: なし'
                    : '登録対象: ${items.length}機種'
                        '(パチンコ ${items.length - slotCount} / スロット $slotCount)',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('キャンセル'),
        ),
        FilledButton(
          onPressed: items.isEmpty ? null : () => Navigator.pop(context, items),
          child: Text(items.isEmpty ? '登録' : '${items.length}機種を登録'),
        ),
      ],
    );
  }
}
