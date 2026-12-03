# Implementation Plan

> **TDD 厳守**（Red → Green → Refactor）。layout・home の view・`config/routes.rb`・モデルには触れない。

- [ ] 1. LocationLabel の共通化（PR #39 のレビュー指摘）
- [ ] 1.1 `LocationLabel::UNSET` と、HomeDashboard / StockCardPresenter が同じ値を参照することのテストを Red で追加し、実装して Green にする
  - _Requirements: 6.1, 6.2, 6.3_

- [ ] 2. StockSearch クエリオブジェクト
- [ ] 2.1 正規化（前後の全角空白の除去、空 → nil、文字列以外 → nil、100 文字での切り詰め）と `active?` を Red → Green
  - _Requirements: 2.3, 2.4, 2.6, 2.8_
- [ ] 2.2 絞り込み（部分一致、英字の大文字小文字、ワイルドカードのエスケープ、並び順と includes の維持）を Red → Green
  - _Requirements: 2.1, 2.2, 2.5, 2.7, 7.1, 7.3_

- [ ] 3. 実データへの切り替え
- [ ] 3.1 fixtures のカード表示・期限順・0 件の空状態・N+1 が無いことの統合テストを Red で追加し、コントローラを実データに切り替えて Green にする
  - _Requirements: 1.1, 1.2, 1.4_
- [ ] 3.2 DummyStocks とそのテストを削除し、view テストを fixtures ベースに置き換える
  - _Requirements: 1.3_

- [ ] 4. 検索 UI
- [ ] 4.1 フォーム（GET、role=search、label、値の保持、sr-only の送信ボタン、クリアリンクの有無）を Red → Green
  - _Requirements: 3.1–3.6, 3.8_
- [ ] 4.2 `q` による絞り込みと件数表示（role=status、エスケープ）を Red → Green
  - _Requirements: 2.1, 4.1–4.4_
- [ ] 4.3 0 件専用の空状態を Red → Green
  - _Requirements: 5.1–5.4_
- [ ] 4.4 `focus=search` の autofocus、`filter` の無視、`q[]` で 200 になることを Red → Green
  - _Requirements: 2.6, 2.9, 3.7_

- [ ] 5. 仕上げ
- [ ] 5.1 フルスイートとトークン検査を Green にし、スコープ外のファイルに差分が無いことを確認する
  - _Requirements: 3.8, 7.2, 7.4_
