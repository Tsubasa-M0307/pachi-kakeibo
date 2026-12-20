# アーキテクチャ設計メモ

## 目的
本アプリは Windows / Android の単一コードベース(Flutter)で動作するが、
将来的に以下への移行・拡張が想定される。

- zip配布(ポータブル版)
- Flutter Web対応、または別途Webフロントエンド化
- バックエンドの差し替え(Firebase → 他サービス)

これらの移行コストを下げるため、以下の層分離ルールを採用する。

## レイヤー構成

```
lib/
  main.dart                  # エントリポイント(プラットフォーム分岐なし)
  app.dart                   # MaterialApp/ルーティング/テーマ定義
  core/
    theme/                   # デザイントークン
    utils/                   # 日付・金額フォーマット等の純粋関数
  models/                    # Store, Machine, Record 等のイミュータブルなデータクラス
                              # (Firestore依存を持たない、プラットフォーム非依存)
  data/
    repositories/             # StoreRepository, MachineRepository, RecordRepository
                              # インターフェース(abstract class)として定義
    local/                    # 端末内保存の実装(現在のバックエンド)
                              # ← バックエンド差し替え時はこの実装と providers/repository_providers.dart のみ交換
  providers/                  # Riverpod Provider定義(状態管理、リポジトリの注入)
  features/
    home/                    # ホーム画面
    record_input/            # 収支入力画面
    store_management/        # 店舗管理画面
    machine_management/      # 機種管理画面
    stats/                   # 集計・グラフ画面
    records_table/           # 収支表画面
    common/                  # 収支表・集計で共通の絞り込みバー
```

## 設計原則(将来の移行性のため)

1. **`models/` と `features/` の画面ロジックは Firebase を直接参照しない。**
   必ず `data/repositories/` の抽象インターフェース経由でアクセスする。
   → Web化やバックエンド差し替え時、`data/firebase/` の実装を差し替えるだけで済む。

2. **プラットフォーム分岐が必要な処理(ファイルパス、ウィンドウサイズ調整等)は
   `core/` 配下に `kIsWeb` / `Platform.isWindows` 等の判定を集約し、
   画面コード側に分岐を書かない。**

3. **状態管理は Riverpod に統一し、UIウィジェットからリポジトリを直接インスタンス化しない。**
   Provider経由での依存注入により、テスト時にモックリポジトリへの差し替えが容易になる。

4. **集計・グラフ用のロジック(勝率・合計・平均計算)は `models/` または
   `core/` 配下の純粋関数として実装し、UIウィジェットに埋め込まない。**
   → Web版でも同じロジックをそのまま再利用できる。

## 現在の構成(2026-12)

- バックエンドは端末内保存(`lib/data/local/`、shared_preferences に JSON で保存)。ログインなし。
- Firebase 実装は `backend_firebase/` に退避(解析・ビルド対象外)。戻し方は同ディレクトリの README。
- 絞り込みは `core/record_filter.dart` の純粋関数でクライアント側で行う(リポジトリは全件を監視)。
- P-WORLD は利用規約上データ取得ができないため、ブラウザで開くリンクと貼り付け一括登録のみ。

この方針により、
将来 Web版やバックエンド変更が必要になった際の手戻りを最小化する。
