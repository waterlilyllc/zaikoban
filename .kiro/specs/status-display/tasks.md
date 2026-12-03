# Implementation Plan

> **TDD 厳守**（Red → Green → Refactor）。routes・layout・items と shopping の view・`StockCardPresenter#url` には触れない。

- [ ] 1. StockStatus
- [ ] 1.1 在庫状態の境界値と `needs_restock?` / `Item#low_stock?` の一致を Red → Green
  - _Requirements: 2.1–2.5_
- [ ] 1.2 期限バッジと在庫状態バッジ（文言・アイコン・クラス、期限なしは nil、未知の tone は KeyError）を Red → Green
  - _Requirements: 1.1–1.3, 3.1, 3.5_

- [ ] 2. shared/_status_badge
- [ ] 2.1 view テスト（data 属性、文言、アイコンの aria-hidden、サイズ）を Red → Green。トークン検査の対象に `shared/` を追加する
  - _Requirements: 3.2–3.4_

- [ ] 3. StockFilter
- [ ] 3.1 正規化（key / label / active?）を Red → Green
  - _Requirements: 6.4_
- [ ] 3.2 expiring / restock / unstored の各条件、順序と includes の維持、StockSearch との併用を Red → Green
  - _Requirements: 6.1–6.3, 6.5, 6.6_

- [ ] 4. 一覧カードへの適用
- [ ] 4.1 StockCardPresenter に `item_total` / `expiry_badge` / `level_badge` / `show_level_badge?` を Red → Green（`url` は変更しない）
  - _Requirements: 4.2, 4.3, 4.5_
- [ ] 4.2 カードを共通バッジに置き換え、在庫状態バッジを追加する（view テストを Red → Green）。StocksHelper の配色対応を削除する
  - _Requirements: 4.1–4.3_

- [ ] 5. ホームへの適用
- [ ] 5.1 値オブジェクトに `expiry_badge` / `level_badge` を追加し、ホームの期限バッジを 3 段階にそろえ、補充バッジを追加する（統合テストを Red → Green）
  - _Requirements: 5.1–5.3_

- [ ] 6. 一覧の filter
- [ ] 6.1 コントローラで filter・合計の集計・N+1 なしを Red → Green
  - _Requirements: 4.4, 6.1–6.6_
- [ ] 6.2 絞り込みチップ、解除リンク（q を保持）、検索フォームの hidden、検索クリア（filter を保持）、0 件時の空状態を Red → Green
  - _Requirements: 7.1–7.6_

- [ ] 7. 仕上げ
- [ ] 7.1 フルスイートとトークン検査を Green にし、スコープ外のファイルに差分が無いことを確認する
  - _Requirements: 8.1, 8.2_
