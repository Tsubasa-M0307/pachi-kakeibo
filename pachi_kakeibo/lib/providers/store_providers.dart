import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/store.dart';
import 'repository_providers.dart';

/// 登録済み店舗一覧を監視する
final storesProvider = StreamProvider<List<Store>>((ref) {
  return ref.watch(storeRepositoryProvider).watchStores();
});
