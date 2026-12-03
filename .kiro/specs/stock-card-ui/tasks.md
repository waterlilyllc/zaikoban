# Implementation Plan

> 進め方: **TDD 厳守**（Red → Green → Refactor）。モデル・`db/`・layout・home（view / presenter）・seed には触れない。

- [ ] 1. StockCardPresenter
- [ ] 1.1 name / url / image_url の単体テストを Red で追加し、最小実装で Green にする
  - _Requirements: 1.1, 1.4, 5.2_
- [ ] 1.2 場所表示（場所のみ / 場所 + 箱 / 箱のみ / どちらも無し / アイコン）を Red → Green
  - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5_
- [ ] 1.3 数量表示（整数 / 0 / 分数 / 帯分数 / 小数 / 単位 / nil）を Red → Green
  - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6_
- [ ] 1.4 期限表示とトーン（nil / 期限切れ / 今日 / N 日 / 3・4・7・8 日の境界 / today の注入と既定値）を Red → Green
  - _Requirements: 1.2, 4.1, 4.2, 4.3, 4.4, 4.5_
- [ ] 1.5 DB クエリが発生しないことのテストを追加する
  - _Requirements: 1.3, 7.4_

- [ ] 2. DummyStocks
- [ ] 2.1 件数・未保存・パターン網羅・クエリなしのテストを Red で追加し、`DummyStocks.build` で Green にする
  - _Requirements: 6.2, 6.3_

- [ ] 3. カード partial の拡張
- [ ] 3.1 期限トーンの配色・`data-tone`、`location_icon`、`stock.url` の採用、フォーカスリングの view テストを Red で追加し、partial を更新して Green にする
  - _Requirements: 4.6, 5.1, 5.3, 5.4, 7.1, 7.2_

- [ ] 4. コントローラ接続
- [ ] 4.1 `/stocks` でダミーのカードが複数表示されることの統合テストを Red で追加し、コントローラを更新して Green にする（空状態のテストは view テストに移す）
  - _Requirements: 6.1, 6.4_

- [ ] 5. 仕上げ
- [ ] 5.1 フルスイートを Green にし、トークン検査を通す。スコープ外ディレクトリに差分が無いことを確認する
  - _Requirements: 7.1, 7.3_
