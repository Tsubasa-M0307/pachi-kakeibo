import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/game_record.dart';
import '../../models/machine.dart';
import '../../models/store.dart';

/// 端末内に全データを JSON で保存するシンプルなデータベース。
///
/// 保存先は shared_preferences(Windows: AppData 配下のファイル、
/// Android: SharedPreferences、Web: localStorage)。
/// 個人の収支記録の件数規模(数千件程度)なら一括読み書きで十分高速。
class LocalDatabase {
  LocalDatabase(this._prefs) {
    _load();
  }

  static const storageKey = 'pachi_kakeibo.db.v1';

  final SharedPreferences _prefs;
  // sync: 変更した瞬間の内容を各購読者に確定させる(連続変更で途中状態が飛ばないように)
  final _changes = StreamController<void>.broadcast(sync: true);

  List<Store> stores = [];
  List<Machine> machines = [];
  List<GameRecord> records = [];

  void _load() {
    final raw = _prefs.getString(storageKey);
    if (raw == null) return;
    final json = jsonDecode(raw) as Map<String, dynamic>;
    stores = [
      for (final e in json['stores'] as List? ?? const [])
        Store.fromJson(e as Map<String, dynamic>),
    ];
    machines = [
      for (final e in json['machines'] as List? ?? const [])
        Machine.fromJson(e as Map<String, dynamic>),
    ];
    records = [
      for (final e in json['records'] as List? ?? const [])
        GameRecord.fromJson(e as Map<String, dynamic>),
    ];
  }

  /// 変更を保存し、監視中の画面へ通知する。
  Future<void> commit() async {
    final json = {
      'version': 1,
      'stores': stores.map((e) => e.toJson()).toList(),
      'machines': machines.map((e) => e.toJson()).toList(),
      'records': records.map((e) => e.toJson()).toList(),
    };
    await _prefs.setString(storageKey, jsonEncode(json));
    _changes.add(null);
  }

  /// [select] の結果を、購読開始時と変更のたびに流す Stream を返す。
  Stream<T> watch<T>(T Function() select) {
    late final StreamController<T> controller;
    StreamSubscription<void>? sub;
    controller = StreamController<T>(
      onListen: () {
        controller.add(select());
        sub = _changes.stream.listen((_) => controller.add(select()));
      },
      onCancel: () => sub?.cancel(),
    );
    return controller.stream;
  }
}
