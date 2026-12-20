import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pworld_link.dart';
import '../../models/store.dart';
import '../../providers/repository_providers.dart';
import '../../providers/store_providers.dart';
import '../machine_management/machine_management_screen.dart';

/// 店舗の新規登録/編集ダイアログ。保存された店舗名を返す(キャンセル時はnull)。
Future<String?> showStoreNameDialog(BuildContext context, {Store? existing}) {
  final controller = TextEditingController(text: existing?.name ?? '');
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(existing == null ? '店舗を登録' : '店舗名を編集'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: controller,
            decoration: const InputDecoration(
              labelText: '店舗名',
              hintText: '例: ○○ホール 駅前店',
            ),
            autofocus: true,
            onSubmitted: (v) => Navigator.pop(context, v.trim()),
          ),
          if (existing == null) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('P-WORLDで店舗名を調べる'),
              onPressed: openPWorld,
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('キャンセル'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          child: const Text('保存'),
        ),
      ],
    ),
  );
}

/// 店舗管理画面: 登録済み店舗の一覧表示・追加・編集・削除
class StoreManagementScreen extends ConsumerWidget {
  const StoreManagementScreen({super.key});

  Future<void> _addOrEdit(
    BuildContext context,
    WidgetRef ref, {
    Store? existing,
  }) async {
    final name = await showStoreNameDialog(context, existing: existing);
    if (name == null || name.isEmpty) return;
    final repo = ref.read(storeRepositoryProvider);
    if (existing == null) {
      await repo.addStore(name);
    } else {
      await repo.updateStore(existing.id, name);
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Store store,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('店舗を削除しますか?'),
        content: Text(
          '「${store.name}」と、この店舗に登録した機種を削除します。\n'
          '過去の収支記録は店舗名・機種名を保持したまま残ります。',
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
    await ref.read(storeRepositoryProvider).deleteStore(store.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storesAsync = ref.watch(storesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('店舗管理'),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.open_in_new),
            label: const Text('P-WORLD'),
            onPressed: openPWorld,
          ),
        ],
      ),
      body: storesAsync.when(
        data: (stores) {
          if (stores.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  '登録済みの店舗はまだありません。\n'
                  '右下の「+」から登録してください。\n'
                  '右上の「P-WORLD」からブラウザで店舗を探せます。',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            itemCount: stores.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final store = stores[index];
              return ListTile(
                leading: const Icon(Icons.store_outlined),
                title: Text(store.name),
                subtitle: const Text('タップで機種を管理'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        MachineManagementScreen(initialStoreId: store.id),
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit),
                      tooltip: '店舗名を編集',
                      onPressed: () =>
                          _addOrEdit(context, ref, existing: store),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: '削除',
                      onPressed: () => _confirmDelete(context, ref, store),
                    ),
                  ],
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text('エラー: $error')),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: '店舗を登録',
        onPressed: () => _addOrEdit(context, ref),
        child: const Icon(Icons.add),
      ),
    );
  }
}
