import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/csv_codec.dart';
import '../../core/utils/format.dart';
import '../../providers/record_providers.dart';
import '../../providers/repository_providers.dart';

const _lastExportKey = 'pachi_kakeibo.lastExportAt';

/// バックアップ画面: 全データの CSV 書き出しと読み込み
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final text = ref.read(backupRepositoryProvider).exportCsv();
      final now = DateTime.now();
      final name = 'pachi_kakeibo_${now.year}'
          '${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}.csv';
      final uri = await FilePicker.saveFile(
        dialogTitle: 'バックアップの保存先を選択',
        fileName: name,
        bytes: utf8.encode(text),
        mimeType: 'text/csv',
        windowsOptions: const WindowsOptions(saveExtensions: ['csv']),
      );
      if (uri == null) return; // キャンセル
      await ref
          .read(sharedPreferencesProvider)
          .setString(_lastExportKey, now.toIso8601String());
      if (!mounted) return;
      setState(() {});
      _showMessage('書き出しました');
    } catch (e) {
      if (mounted) _showMessage('書き出しに失敗しました: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    setState(() => _busy = true);
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: 'バックアップのCSVを選択',
        type: FileType.custom,
        allowedExtensions: const ['csv'],
      );
      if (file == null) return; // キャンセル

      final String text;
      try {
        text = utf8.decode(await file.readAsBytes());
      } on FormatException {
        if (mounted) {
          await _showInfo(
            '文字コードを読み取れません',
            'このファイルは UTF-8 ではないようです。\n'
                'Excel で保存し直す場合は、ファイルの種類で「CSV UTF-8(コンマ区切り)」を選んでください。',
          );
        }
        return;
      }

      final parsed = parseCsv(text);
      if (!mounted) return;
      if (parsed.rows.isEmpty) {
        await _showInfo(
          '読み込める行がありません',
          parsed.errors.isEmpty ? 'ファイルにデータがありません。' : parsed.errors.take(10).join('\n'),
        );
        return;
      }

      final recordCount = parsed.rows.where((r) => r.isRecord).length;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('「${file.name}」を読み込みますか?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('記録 $recordCount件 を含む ${parsed.rows.length}行 を読み込みます。'),
                const SizedBox(height: 8),
                const Text(
                  '今のデータは消えません。追加されるだけです。\n'
                  '店舗・機種は名前で照合し、ないものだけ登録します。\n'
                  'すでにある記録と同じ内容の行はスキップします。',
                ),
                if (parsed.errors.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    '読み取れない行が ${parsed.errors.length}行 あります(この行は読み込みません):',
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    parsed.errors.take(10).join('\n') +
                        (parsed.errors.length > 10 ? '\n…ほか${parsed.errors.length - 10}行' : ''),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('キャンセル'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('読み込む'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;

      final s = await ref.read(backupRepositoryProvider).importRows(parsed.rows);
      if (!mounted) return;
      await _showInfo(
        '読み込みました',
        '記録: ${s.addedRecords}件 追加'
            '${s.skippedRecords > 0 ? '(同じ内容の ${s.skippedRecords}件 はスキップ)' : ''}\n'
            '店舗: ${s.addedStores}件 追加\n'
            '機種: ${s.addedMachines}件 追加',
      );
    } catch (e) {
      if (mounted) _showMessage('読み込みに失敗しました: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showInfo(String title, String body) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(allRecordsProvider).valueOrNull ?? const [];
    final lastRaw = ref.read(sharedPreferencesProvider).getString(_lastExportKey);
    final last = lastRaw == null ? null : DateTime.tryParse(lastRaw);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('バックアップ')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'データはこの端末の中にだけ保存されています。'
                'アプリを削除したり端末が故障したりすると消えてしまうので、'
                'ときどき CSV に書き出して、別の場所(USBメモリやクラウドなど)に保存してください。',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('書き出し', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      Text(
                        '記録 ${records.length}件 と、登録した店舗・機種をすべて CSV に保存します。'
                        'Excel でもそのまま開けます。',
                      ),
                      const SizedBox(height: 4),
                      Text(
                        last == null
                            ? 'まだ書き出したことがありません'
                            : '前回の書き出し: ${formatDate(last)} '
                                '${last.hour}:${last.minute.toString().padLeft(2, '0')}',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        icon: const Icon(Icons.file_download_outlined),
                        label: const Text('CSV に書き出す'),
                        onPressed: _busy ? null : _export,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('読み込み', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      const Text(
                        '書き出した CSV を読み込んで、データを戻します。'
                        '今のデータは消えず、ない分だけ追加されます。'
                        '別の端末へデータを移すときにも使えます。',
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.file_upload_outlined),
                        label: const Text('CSV を読み込む'),
                        onPressed: _busy ? null : _import,
                      ),
                    ],
                  ),
                ),
              ),
              if (_busy) ...[
                const SizedBox(height: 16),
                const Center(child: CircularProgressIndicator()),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
