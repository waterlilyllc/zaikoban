# Implementation Plan

> 進め方: **TDD 厳守**（Red → Green → Refactor）。モデル・`db/`・layout・home（view / presenter）・seed には触れない。

- [x] 1. StockCardPresenter
- [x] 1.1 name / url / image_url の単体テストを Red で追加し、最小実装で Green にする
  - _Requirements: 1.1, 1.4, 5.2_
- [x] 1.2 場所表示（場所のみ / 場所 + 箱 / 箱のみ / どちらも無し / アイコン）を Red → Green
  - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5_
- [x] 1.3 数量表示（整数 / 0 / 分数 / 帯分数 / 小数 / 単位 / nil）を Red → Green
  - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6_
- [x] 1.4 期限表示とトーン（nil / 期限切れ / 今日 / N 日 / 3・4・7・8 日の境界 / today の注入と既定値）を Red → Green
  - _Requirements: 1.2, 4.1, 4.2, 4.3, 4.4, 4.5_
- [x] 1.5 DB クエリが発生しないことのテストを追加する
  - _Requirements: 1.3, 7.4_

- [x] 2. DummyStocks
- [x] 2.1 件数・未保存・パターン網羅・クエリなしのテストを Red で追加し、`DummyStocks.build` で Green にする
  - _Requirements: 6.2, 6.3_

- [x] 3. カード partial の拡張
- [x] 3.1 期限トーンの配色・`data-tone`、`location_icon`、`stock.url` の採用、フォーカスリングの view テストを Red で追加し、partial を更新して Green にする
  - _Requirements: 4.6, 5.1, 5.3, 5.4, 7.1, 7.2_

- [x] 4. コントローラ接続
- [x] 4.1 `/stocks` でダミーのカードが複数表示されることの統合テストを Red で追加し、コントローラを更新して Green にする（空状態のテストは view テストに移す）
  - _Requirements: 6.1, 6.4_

- [x] 5. 仕上げ
- [x] 5.1 フルスイートを Green にし、トークン検査を通す。スコープ外ディレクトリに差分が無いことを確認する
  - _Requirements: 7.1, 7.3_

- [x] 6. TICKET-003 との規則の共有（PR #37 マージ後）
- [x] 6.1 `origin/master` に rebase し、`QuantityLabel` / `ExpiryLabel` の単体テストを Red で追加する
  - _Requirements: 3.1–3.6, 4.1–4.5_
- [x] 6.2 共通フォーマッタを実装して Green にし、`HomeDashboard::QuantityFormat` / `ExpiringStock` と `StockCardPresenter` を委譲に置き換える（既存テストはすべて Green を維持）
  - _Requirements: 1.1, 3.x, 4.x_
- [x] 6.3 期限バッジの warning 配色をホームと揃え、presenter テストの重複ケースを整理する
  - _Requirements: 4.6, 7.1_

## Implementation Validation（validate-impl 結果）

**判定: GO**（TICKET-003 / 022 マージ後の master に rebase したフルスイート: 311 runs / 1133 assertions / 0 failures）

- 要件カバレッジ:
  - Req 1–4: `stock_card_presenter_test.rb` と共通フォーマッタのテスト（`quantity_label_test.rb` / `expiry_label_test.rb`）
  - Req 6.2–6.3: `dummy_stocks_test.rb`
  - Req 4.6・5.x: `stocks_view_test.rb`
  - Req 6.1・6.4: `stocks_controller_test.rb`
  - Req 7.1: 共有のトークン検査
- DB 非依存: presenter / ダミーデータ / `GET /stocks` の各テストで、SCHEMA 以外の SQL が発行されないことを確認した。
- スコープ: `app/models/`・`db/`・`app/views/layouts/`・`app/views/home/`・`lib/`・`config/` に差分なし。ホームの presenter は、コーディネーターの指示どおり共通フォーマッタへの委譲のみ変更した（`quantity_format.rb` / `expiring_stock.rb`。公開インターフェースと既存テストは変更なし）。
- 申し送り:
  - DB 取得への置き換え時は `includes(:item, :location, box: :location)` で N+1 を防ぎ、置き換え後に `DummyStocks` を削除する。
  - 詳細 URL は `StockCardPresenter::DETAIL_URL_PLACEHOLDER` を TICKET-008 で差し替える。
