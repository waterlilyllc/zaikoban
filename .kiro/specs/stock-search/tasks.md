# Implementation Plan

> **TDD 厳守**（Red → Green → Refactor）。layout・home の view・`config/routes.rb`・モデルには触れない。

- [x] 1. LocationLabel の共通化（PR #39 のレビュー指摘）
- [x] 1.1 `LocationLabel::UNSET` と、HomeDashboard / StockCardPresenter が同じ値を参照することのテストを Red で追加し、実装して Green にする
  - _Requirements: 6.1, 6.2, 6.3_

- [x] 2. StockSearch クエリオブジェクト
- [x] 2.1 正規化（前後の全角空白の除去、空 → nil、文字列以外 → nil、100 文字での切り詰め）と `active?` を Red → Green
  - _Requirements: 2.3, 2.4, 2.6, 2.8_
- [x] 2.2 絞り込み（部分一致、英字の大文字小文字、ワイルドカードのエスケープ、並び順と includes の維持）を Red → Green
  - _Requirements: 2.1, 2.2, 2.5, 2.7, 7.1, 7.3_

- [x] 3. 実データへの切り替え
- [x] 3.1 fixtures のカード表示・期限順・0 件の空状態・N+1 が無いことの統合テストを Red で追加し、コントローラを実データに切り替えて Green にする
  - _Requirements: 1.1, 1.2, 1.4_
- [x] 3.2 DummyStocks とそのテストを削除し、view テストを fixtures ベースに置き換える
  - _Requirements: 1.3_

- [x] 4. 検索 UI
- [x] 4.1 フォーム（GET、role=search、label、値の保持、sr-only の送信ボタン、クリアリンクの有無）を Red → Green
  - _Requirements: 3.1–3.6, 3.8_
- [x] 4.2 `q` による絞り込みと件数表示（role=status、エスケープ）を Red → Green
  - _Requirements: 2.1, 4.1–4.4_
- [x] 4.3 0 件専用の空状態を Red → Green
  - _Requirements: 5.1–5.4_
- [x] 4.4 `focus=search` の autofocus、`filter` の無視、`q[]` で 200 になることを Red → Green
  - _Requirements: 2.6, 2.9, 3.7_

- [x] 5. 仕上げ
- [x] 5.1 フルスイートとトークン検査を Green にし、スコープ外のファイルに差分が無いことを確認する
  - _Requirements: 3.8, 7.2, 7.4_

## Implementation Validation（validate-impl 結果）

**判定: GO**（TICKET-020 / TICKET-004 マージ後の master に rebase したフルスイート: 392 runs / 1392 assertions / 0 failures）

- 要件カバレッジ:
  - Req 1: `stocks_controller_test.rb`（期限順、在庫 0 件の空状態、件数を増やしてもクエリ数が一定）
  - Req 2: `test/queries/stock_search_test.rb`（正規化、英字の大文字小文字、ワイルドカード、切り詰め、順序と includes の維持、文字列以外）と統合テスト（filter の無視、`q[]` / `q[a]`）
  - Req 3〜5: 統合テスト（フォーム属性、label、値の保持、クリアリンク、autofocus、件数表示、0 件の空状態、XSS）
  - Req 6: `location_label_test.rb`
  - Req 7.4: 共有のトークン検査（新しい partial を含む）
- TICKET-004 との整合: `?focus=search` の契約（home-navigation design.md）に合わせた。クリアリンクと 0 件時のリンクには共有の `focus_ring_class` を適用した。
- 実装中の気づき:
  - `form_with` の `role` は `html:` で渡す必要がある。
  - `includes` は結果が 0 件だと preload のクエリを発行しない。そのため N+1 のテストは、1 件以上ある状態を基準に比較している。
- スコープ: layout・home の view・`config/routes.rb`・モデル・db に差分なし。ホームの presenter は `UNSET_LOCATION_LABEL` の参照先の変更のみ。
- 申し送り:
  - TICKET-019: `StockSearch` と同じ形で filter のクエリオブジェクトを追加し、`StocksController#index` で組み合わせる。
  - TICKET-018: `_empty_state` / `_no_results` の文言とイラストを磨き込む。
  - 表記ゆれ（全角半角、ひらがなカタカナ）の吸収と、件数増加時の `pg_trgm` 対応は将来課題。
