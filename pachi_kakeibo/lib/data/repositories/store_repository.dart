import '../../models/store.dart';

/// 店舗リポジトリの抽象インターフェース。
/// UI/Provider層はこのインターフェースにのみ依存し、
/// Firebase等の具体的なバックエンド実装を意識しない。
abstract class StoreRepository {
  /// 店舗一覧をリアルタイムに監視する
  Stream<List<Store>> watchStores();

  /// 店舗を新規登録する
  Future<Store> addStore(String name);

  /// 店舗名を更新する
  Future<void> updateStore(String storeId, String name);

  /// 店舗を削除する(紐づく機種・記録の名前はそのまま保持される想定)
  Future<void> deleteStore(String storeId);
}
