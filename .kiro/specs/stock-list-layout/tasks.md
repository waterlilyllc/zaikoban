# Implementation Plan

> 進め方: **TDD 厳守**。各 sub-task は Red（失敗テスト先行）→ Green（最小実装）→ Refactor の順に進める。`app/views/home/`・`db/`・`app/models/` には触れない（layout は 6.3 の `<title>` 1 行のみ）。

- [x] 1. ルーティングとコントローラ
- [x] 1.1 `/stocks` の routing テストを Red で追加する
  - `/stocks` → `stocks#index`、`stocks_path`、`/` と `/up` の維持、show 等が存在しないことを検証する
  - _Requirements: 1.1, 1.3, 1.4, 1.5, 11.1_
- [x] 1.2 `resources :stocks, only: :index` を追加して Green にする
  - _Requirements: 1.1, 1.3, 1.5_
- [x] 1.3 `GET /stocks` の 200 応答テストを Red で追加し、`StocksController#index`（`@stocks = []`）と `stocks/index` を作成して Green にする
  - _Requirements: 1.2, 1.6, 11.1_

- [x] 2. 画面最外殻とブロック構成
- [x] 2.1 最外殻コンテナ・タイトル提供・ブロック順のテストを Red で追加する
  - `stock-list-root` のクラス（FIX `<body>` 由来、`md:hidden` 無し、`max-w-md mx-auto`）
  - header → search → categories → list(main) → fab → bottom-nav の出現順
  - _Requirements: 2.1, 2.3, 2.6, 9.6, 11.2_
- [x] 2.2 `stocks/index` に最外殻・`content_for :title`・`.hide-scrollbar` スタイルを実装し、各 partial を空殻で作成して Green にする
  - _Requirements: 2.1, 2.2, 2.3, 2.5, 2.6, 2.7_

- [x] 3. 各ブロックの FIX 移植（ブロックごとに Red → Green）
- [x] 3.1 ヘッダー（見出し「備蓄」、戻るリンク aria-label / href）
  - _Requirements: 3.1, 3.2, 3.3, 3.4, 2.4_
- [x] 3.2 検索バー（role=search、placeholder、aria-label、form 無し）
  - _Requirements: 4.1, 4.2, 4.3, 4.4_
- [x] 3.3 カテゴリチップ（5 個・順序・aria-pressed・type=button・hide-scrollbar）
  - _Requirements: 5.1, 5.2, 5.3, 5.4, 5.5_
- [x] 3.4 FAB（aria-label「備蓄を追加」）とボトムナビ（aria-label、4 項目、aria-current、root / stocks リンク）
  - _Requirements: 8.1, 8.2, 8.3, 8.4, 8.5_

- [x] 4. リストコンテナ・カード・空状態
- [x] 4.1 0 件時に `main` 内へ空状態が出るテストを Red で追加し、`_empty_state` と出し分けを実装して Green にする
  - _Requirements: 6.1, 7.1, 7.3, 7.4, 11.4_
- [x] 4.2 カード partial の view テスト（構造・全面リンク・「使った」・nil 耐性・エスケープ）を Red で追加し、`_stock_card` を FIX から移植して Green にする
  - _Requirements: 6.3, 6.4, 6.5, 6.6, 6.7, 6.8, 9.4, 11.3_
- [x] 4.3 `@stocks` 2 件で `stocks/index` を描画し、カード 2 件・空状態無しとなる view テストを Red で追加し、collection rendering で Green にする
  - _Requirements: 6.2, 7.2, 9.3, 11.4_

- [x] 5. 横断的品質とリファクタ
- [x] 5.1 全 `button` の `type`、全アイコンの `aria-hidden` を検証する横断テストを追加し、Green を確認する
  - _Requirements: 9.1, 9.2_
- [x] 5.2 全テスト Green を維持したまま重複・命名を整理し、スコープ外ディレクトリに差分が無いことを `git diff --stat` で確認する
  - _Requirements: 10.1, 10.2, 10.3_

- [x] 6. TICKET-002 マージ後のトークン採用（PR #34 レビュー対応）
- [x] 6.1 `origin/master` に rebase し、`DesignTokens` / `icon` ヘルパ / tech.md の規約を確認する
- [x] 6.2 トークン使用の静的検査を `test/support/view_token_usage.rb` に共通化し、stocks 向け検査を Red で追加する（任意値のフォント指定の検出を追加）
  - _Requirements: 12.1, 12.2, 12.3, 12.5_
- [x] 6.3 `/stocks` のタイトル「備蓄一覧 - 在庫番」と `/` の既定タイトルのテストを Red で追加し、layout の `<title>` を `content_for` に対応させて Green にする
  - _Requirements: 2.7, 2.8_
- [x] 6.4 stocks の view の任意値の色・フォント・`slate-*`・`text-white`・アイコン直書きをトークンクラスと `icon` ヘルパに置換して Green にする
  - _Requirements: 2.4, 12.1, 12.2, 12.3, 12.4_

## Implementation Validation（validate-impl 結果）

**判定: GO**（TICKET-002 / TICKET-021 マージ後の master に rebase したフルスイート: 167 runs / 738 assertions / 0 failures）

- 要件カバレッジ: Req 1–11 の全受入基準を統合テスト（`test/controllers/stocks_controller_test.rb`）と view テスト（`test/views/stocks_view_test.rb`）で検証。Req 9.5 / 9.6 の表示幅は手動確認項目。
- 設計整合: partial 構成・ローカル変数インターフェース・`data-testid` 命名は design.md どおり。
- スコープ: `app/views/home/`・`db/`・`app/models/` に差分なし。layout は `<title>` 1 行のみ。`test/views/home_token_usage_test.rb` は共通モジュール利用へリファクタ（検査内容は同等で、任意値のフォント指定の検出を追加）。
- 未対応だった制約（トークン未適用・タイトル）は TICKET-002 マージ後に本 PR で解消済み。
