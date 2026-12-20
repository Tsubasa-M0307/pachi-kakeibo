# Firebase バックエンド(退避中)

現在アプリは端末内保存(`lib/data/local/`)で動作しています。
ここには以前の Firebase 実装(Firestore リポジトリ・認証・ログイン画面)を退避しています。
`analysis_options.yaml` で解析対象から除外しており、ビルドには含まれません。

## Firebase に戻す手順
1. `pubspec.yaml` に `firebase_core` / `firebase_auth` / `cloud_firestore` / `google_sign_in`(^7系) を追加
2. `flutterfire configure` で `lib/firebase_options.dart` を生成
3. `firebase/` を `lib/data/firebase/`、`auth_repository.dart` を `lib/data/repositories/`、`auth/` を `lib/features/auth/` に戻す
4. `lib/providers/repository_providers.dart` を `repository_providers_firebase.dart.txt` の内容を参考に Firestore 実装へ差し替え
5. 各 Firestore リポジトリの `toMap` には日付が DateTime で入っている点に注意(モデル側に残してあります)
