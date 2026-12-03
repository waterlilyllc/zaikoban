# Implementation Plan

> **TDD 厳守**（Red → Green → Refactor）。routes、items / shopping / home restock には触れない。

- [ ] 1. StockRegistration
- [ ] 1.1 量の全角数字の正規化を Red → Green
  - _Requirements: 3.1_
- [ ] 1.2 `location_name` / `box_name` の検証（長さ、箱名だけの入力の規則）を Red → Green
  - _Requirements: 2.5–2.7_
- [ ] 1.3 場所・箱の find-or-create（正規化、場所の中での箱の検索、一意制約違反時の再試行、ロールバック）と `created_summary` を Red → Green
  - _Requirements: 2.1–2.4, 2.8–2.10_

- [ ] 2. コントローラと view
- [ ] 2.1 Strong Parameters と notice を Red → Green
  - _Requirements: 2.10_
- [ ] 2.2 テキスト入力と datalist（全件 / 場所ごと）、補足文、スクリプトの DOM 契約、クエリ数が一定であることを Red → Green
  - _Requirements: 1.1–1.6, 4.1_

- [ ] 3. 仕上げ
- [ ] 3.1 トークン検査とフルスイートを Green にし、スコープを確認する
  - _Requirements: 4.2, 4.3_
