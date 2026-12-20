import '../../models/machine.dart';
import '../../models/machine_category.dart';

/// 機種リポジトリの抽象インターフェース(店舗に紐づく)
abstract class MachineRepository {
  /// 指定店舗の機種一覧をリアルタイムに監視する
  Stream<List<Machine>> watchMachines(String storeId);

  /// 機種を新規登録する
  Future<Machine> addMachine(
    String storeId,
    String name,
    MachineCategory category,
  );

  /// 機種をまとめて登録する(貼り付けによる一括登録用)
  Future<List<Machine>> addMachines(
    String storeId,
    List<(String, MachineCategory)> items,
  );

  /// 機種情報を更新する
  Future<void> updateMachine(
    String storeId,
    String machineId,
    String name,
    MachineCategory category,
  );

  /// 機種を削除する(紐づく記録の名前はそのまま保持される)
  Future<void> deleteMachine(String storeId, String machineId);
}
