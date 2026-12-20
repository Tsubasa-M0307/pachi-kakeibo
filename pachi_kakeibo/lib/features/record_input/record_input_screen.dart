import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/stats_calculator.dart';
import '../../core/theme/amount_colors.dart';
import '../../core/utils/format.dart';
import '../../models/game_record.dart';
import '../../models/machine.dart';
import '../../models/machine_category.dart';
import '../../models/store.dart';
import '../../providers/machine_providers.dart';
import '../../providers/record_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/store_providers.dart';
import '../machine_management/machine_management_screen.dart';
import '../store_management/store_management_screen.dart';

/// 収支の入力方法
enum _InputMode { investPayout, amountOnly }

/// 収支入力画面: 日付・店舗・機種・投資/回収(または収支)・メモを入力して保存する。
/// [existing] を渡すと編集モードになる。
class RecordInputScreen extends ConsumerStatefulWidget {
  const RecordInputScreen({super.key, this.existing});

  final GameRecord? existing;

  @override
  ConsumerState<RecordInputScreen> createState() => _RecordInputScreenState();
}

class _RecordInputScreenState extends ConsumerState<RecordInputScreen> {
  late DateTime _date;
  String? _storeId;
  String? _machineId;
  late _InputMode _mode;
  final _investController = TextEditingController();
  final _payoutController = TextEditingController();
  final _amountController = TextEditingController();
  final _memoController = TextEditingController();
  bool _isSaving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _date = e.date;
      _storeId = e.storeId;
      _machineId = e.machineId;
      final hasDetail = e.investment != null && e.payout != null;
      _mode = hasDetail ? _InputMode.investPayout : _InputMode.amountOnly;
      _investController.text = e.investment?.toString() ?? '';
      _payoutController.text = e.payout?.toString() ?? '';
      _amountController.text = e.amount.toString();
      _memoController.text = e.memo;
    } else {
      _date = dateOnly(DateTime.now());
      _mode = _InputMode.investPayout;
      // 前回と同じ店舗を初期選択しておく(同じ店に通うことが多いため)
      final recent = ref.read(allRecordsProvider).valueOrNull;
      if (recent != null && recent.isNotEmpty) _storeId = recent.first.storeId;
    }
  }

  @override
  void dispose() {
    _investController.dispose();
    _payoutController.dispose();
    _amountController.dispose();
    _memoController.dispose();
    super.dispose();
  }

  int? get _investment => parseAmount(_investController.text);
  int? get _payout => parseAmount(_payoutController.text);

  /// 入力内容から計算した収支(未入力ならnull)
  int? get _amount {
    if (_mode == _InputMode.amountOnly) {
      return parseAmount(_amountController.text);
    }
    final invest = _investment;
    final payout = _payout;
    if (invest == null && payout == null) return null;
    return (payout ?? 0) - (invest ?? 0);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = dateOnly(picked));
  }

  Future<void> _quickAddStore() async {
    final name = await showStoreNameDialog(context);
    if (name == null || name.isEmpty) return;
    final store = await ref.read(storeRepositoryProvider).addStore(name);
    setState(() {
      _storeId = store.id;
      _machineId = null;
    });
  }

  Future<void> _quickAddMachine() async {
    final storeId = _storeId;
    if (storeId == null) return;
    final saved = await showDialog<(String, MachineCategory)>(
      context: context,
      builder: (_) => const MachineDialog(),
    );
    if (saved == null) return;
    final machine = await ref
        .read(machineRepositoryProvider)
        .addMachine(storeId, saved.$1, saved.$2);
    setState(() => _machineId = machine.id);
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _save(List<Store> stores, List<Machine> machines) async {
    final e = widget.existing;
    final store = stores.where((s) => s.id == _storeId).firstOrNull;
    final machine = machines.where((m) => m.id == _machineId).firstOrNull;
    // 編集時、店舗・機種が削除済みなら記録に残っている名前をそのまま使う
    final storeName =
        store?.name ?? (e != null && e.storeId == _storeId ? e.storeName : null);
    final machineName = machine?.name ??
        (e != null && e.machineId == _machineId ? e.machineName : null);
    if (_storeId == null || storeName == null) {
      return _showMessage('店舗を選択してください');
    }
    if (_machineId == null || machineName == null) {
      return _showMessage('機種を選択してください');
    }
    final amount = _amount;
    if (amount == null) {
      return _showMessage(_mode == _InputMode.amountOnly
          ? '収支を入力してください(例: -5000)'
          : '投資額か回収額を入力してください');
    }

    setState(() => _isSaving = true);
    final repo = ref.read(recordRepositoryProvider);
    final now = DateTime.now();
    final detail = _mode == _InputMode.investPayout;
    final record = GameRecord(
      id: e?.id ?? '',
      date: _date,
      storeId: _storeId!,
      storeName: storeName,
      machineId: _machineId!,
      machineName: machineName,
      category: machine?.category ?? e!.category,
      investment: detail ? (_investment ?? 0) : null,
      payout: detail ? (_payout ?? 0) : null,
      amount: amount,
      result: resultFromAmount(amount),
      memo: _memoController.text.trim(),
      createdAt: e?.createdAt ?? now,
      updatedAt: now,
    );

    try {
      if (_isEdit) {
        await repo.updateRecord(record);
        if (mounted) Navigator.pop(context);
        return;
      }
      await repo.addRecord(record);
      if (!mounted) return;
      _showMessage('記録しました(${formatYen(amount, signed: true)})');
      setState(() {
        _investController.clear();
        _payoutController.clear();
        _amountController.clear();
        _memoController.clear();
      });
    } catch (err) {
      if (mounted) _showMessage('保存に失敗しました: $err');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('この記録を削除しますか?'),
        content: const Text('削除した記録は元に戻せません。'),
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
    await ref.read(recordRepositoryProvider).deleteRecord(widget.existing!.id);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final stores = ref.watch(storesProvider).valueOrNull ?? const <Store>[];
    final storeId = _storeId;
    final machines = storeId == null
        ? const <Machine>[]
        : ref.watch(machinesProvider(storeId)).valueOrNull ??
            const <Machine>[];
    final e = widget.existing;
    final amount = _amount;

    // 選択肢にない(削除済み)店舗・機種を編集中なら、記録上の名前で表示する
    final storeItems = <DropdownMenuItem<String>>[
      for (final s in stores) DropdownMenuItem(value: s.id, child: Text(s.name)),
      if (e != null &&
          storeId == e.storeId &&
          !stores.any((s) => s.id == e.storeId))
        DropdownMenuItem(value: e.storeId, child: Text('${e.storeName}(削除済み)')),
    ];
    final machineItems = <DropdownMenuItem<String>>[
      for (final m in machines)
        DropdownMenuItem(
          value: m.id,
          child: Text('${m.name}  [${m.category.label}]'),
        ),
      if (e != null &&
          _machineId == e.machineId &&
          storeId == e.storeId &&
          !machines.any((m) => m.id == e.machineId))
        DropdownMenuItem(
          value: e.machineId,
          child: Text('${e.machineName}(削除済み)'),
        ),
    ];
    final validStoreId =
        storeItems.any((i) => i.value == storeId) ? storeId : null;
    final validMachineId =
        machineItems.any((i) => i.value == _machineId) ? _machineId : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? '記録を編集' : '収支を記録'),
        actions: [
          if (_isEdit)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: '削除',
              onPressed: _delete,
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today),
                label: Text(formatDate(_date)),
                onPressed: _pickDate,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  alignment: Alignment.centerLeft,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('store-$validStoreId-${storeItems.length}'),
                      decoration: const InputDecoration(
                        labelText: '店舗',
                        border: OutlineInputBorder(),
                      ),
                      isExpanded: true,
                      initialValue: validStoreId,
                      hint: Text(stores.isEmpty ? '右のボタンで店舗を登録' : '選択してください'),
                      items: storeItems,
                      onChanged: (id) => setState(() {
                        _storeId = id;
                        _machineId = null;
                      }),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_business),
                    tooltip: '店舗を新規登録',
                    onPressed: _quickAddStore,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey(
                          'machine-$storeId-$validMachineId-${machineItems.length}'),
                      decoration: const InputDecoration(
                        labelText: '機種',
                        border: OutlineInputBorder(),
                      ),
                      isExpanded: true,
                      initialValue: validMachineId,
                      hint: Text(storeId == null
                          ? '先に店舗を選択'
                          : machines.isEmpty
                              ? '右のボタンで機種を登録'
                              : '選択してください'),
                      items: machineItems,
                      onChanged: (id) => setState(() => _machineId = id),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add),
                    tooltip: 'この店舗に機種を登録',
                    onPressed: storeId == null ? null : _quickAddMachine,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SegmentedButton<_InputMode>(
                segments: const [
                  ButtonSegment(
                    value: _InputMode.investPayout,
                    label: Text('投資・回収で入力'),
                  ),
                  ButtonSegment(
                    value: _InputMode.amountOnly,
                    label: Text('収支だけ入力'),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (s) => setState(() => _mode = s.first),
              ),
              const SizedBox(height: 16),
              if (_mode == _InputMode.investPayout)
                Row(
                  children: [
                    Expanded(
                      child: _YenField(
                        controller: _investController,
                        label: '投資額',
                        onChanged: () => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _YenField(
                        controller: _payoutController,
                        label: '回収額',
                        onChanged: () => setState(() {}),
                      ),
                    ),
                  ],
                )
              else
                _YenField(
                  controller: _amountController,
                  label: '収支(マイナス可)',
                  hint: '例: -5000',
                  signed: true,
                  onChanged: () => setState(() {}),
                ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Text('収支'),
                      const Spacer(),
                      Text(
                        amount == null ? '—' : formatYen(amount, signed: true),
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              color: amount == null ? null : amountColor(amount),
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(width: 12),
                      if (amount != null)
                        Chip(label: Text(resultFromAmount(amount).label)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _memoController,
                decoration: const InputDecoration(
                  labelText: 'メモ(任意)',
                  hintText: '台番号、イベント、設定推測など',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _isSaving ? null : () => _save(stores, machines),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_isEdit ? '更新する' : '保存する'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _YenField extends StatelessWidget {
  const _YenField({
    required this.controller,
    required this.label,
    required this.onChanged,
    this.hint,
    this.signed = false,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool signed;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: '円',
        border: const OutlineInputBorder(),
      ),
      keyboardType: TextInputType.numberWithOptions(signed: signed),
      onChanged: (_) => onChanged(),
    );
  }
}
