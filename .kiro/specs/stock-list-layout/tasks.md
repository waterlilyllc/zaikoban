# Implementation Plan

> 進め方: **TDD 厳守**。各 sub-task は Red（失敗テスト先行）→ Green（最小実装）→ Refactor の順に進める。`app/views/layouts/`・`app/views/home/`・`db/`・`app/models/` には触れない。

- [ ] 1. ルーティングとコントローラ
- [ ] 1.1 `/stocks` の routing テストを Red で追加する
  - `/stocks` → `stocks#index`、`stocks_path`、`/` と `/up` の維持、show 等が存在しないことを検証する
  - _Requirements: 1.1, 1.3, 1.4, 1.5, 11.1_
- [ ] 1.2 `resources :stocks, only: :index` を追加して Green にする
  - _Requirements: 1.1, 1.3, 1.5_
- [ ] 1.3 `GET /stocks` の 200 応答テストを Red で追加し、`StocksController#index`（`@stocks = []`）と `stocks/index` を作成して Green にする
  - _Requirements: 1.2, 1.6, 11.1_

- [ ] 2. 画面最外殻とブロック構成
- [ ] 2.1 最外殻コンテナ・タイトル提供・ブロック順のテストを Red で追加する
  - `stock-list-root` のクラス（FIX `<body>` 由来、`md:hidden` 無し、`max-w-md mx-auto`）
  - header → search → categories → list(main) → fab → bottom-nav の出現順
  - _Requirements: 2.1, 2.3, 2.6, 9.6, 11.2_
- [ ] 2.2 `stocks/index` に最外殻・`content_for :title`・`.hide-scrollbar` スタイルを実装し、各 partial を空殻で作成して Green にする
  - _Requirements: 2.1, 2.2, 2.3, 2.5, 2.6, 2.7_

- [ ] 3. 各ブロックの FIX 移植（ブロックごとに Red → Green）
- [ ] 3.1 ヘッダー（見出し「備蓄」、戻るリンク aria-label / href）
  - _Requirements: 3.1, 3.2, 3.3, 3.4, 2.4_
- [ ] 3.2 検索バー（role=search、placeholder、aria-label、form 無し）
  - _Requirements: 4.1, 4.2, 4.3, 4.4_
- [ ] 3.3 カテゴリチップ（5 個・順序・aria-pressed・type=button・hide-scrollbar）
  - _Requirements: 5.1, 5.2, 5.3, 5.4, 5.5_
- [ ] 3.4 FAB（aria-label「備蓄を追加」）とボトムナビ（aria-label、4 項目、aria-current、root / stocks リンク）
  - _Requirements: 8.1, 8.2, 8.3, 8.4, 8.5_

- [ ] 4. リストコンテナ・カード・空状態
- [ ] 4.1 0 件時に `main` 内へ空状態が出るテストを Red で追加し、`_empty_state` と出し分けを実装して Green にする
  - _Requirements: 6.1, 7.1, 7.3, 7.4, 11.4_
- [ ] 4.2 カード partial の view テスト（構造・全面リンク・「使った」・nil 耐性・エスケープ）を Red で追加し、`_stock_card` を FIX から移植して Green にする
  - _Requirements: 6.3, 6.4, 6.5, 6.6, 6.7, 6.8, 9.4, 11.3_
- [ ] 4.3 `@stocks` 2 件で `stocks/index` を描画し、カード 2 件・空状態無しとなる view テストを Red で追加し、collection rendering で Green にする
  - _Requirements: 6.2, 7.2, 9.3, 11.4_

- [ ] 5. 横断的品質とリファクタ
- [ ] 5.1 全 `button` の `type`、全アイコンの `aria-hidden` を検証する横断テストを追加し、Green を確認する
  - _Requirements: 9.1, 9.2_
- [ ] 5.2 全テスト Green を維持したまま重複・命名を整理し、スコープ外ディレクトリに差分が無いことを `git diff --stat` で確認する
  - _Requirements: 10.1, 10.2, 10.3_
