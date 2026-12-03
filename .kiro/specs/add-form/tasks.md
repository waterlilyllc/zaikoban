# Implementation Plan

> **TDD 厳守**（Red → Green → Refactor）。routes は stocks の 1 行だけ変更する。items と shopping の view には触れない。

- [ ] 1. StockRegistration
- [ ] 1.1 検証（名前・量・単位・期限・場所・箱、境界値）を Red → Green
  - _Requirements: 2.1–2.8_
- [ ] 1.2 登録（find-or-create、単位の扱い、ロールバック、一意制約違反時の再試行）を Red → Green
  - _Requirements: 3.1–3.5_

- [ ] 2. ルートとコントローラ
- [ ] 2.1 `resources :stocks` に create を追加し、new / create（成功時のリダイレクトと notice、失敗時の 422、Strong Parameters）を Red → Green
  - _Requirements: 1.1, 1.7, 4.1, 4.2, 4.5, 5.2_

- [ ] 3. フォームの view
- [ ] 3.1 フォームの表示（label、inputmode、date、select と optgroup、slot、戻るリンク、タイトル）を Red → Green。プレースホルダを削除する
  - _Requirements: 1.1–1.7_
- [ ] 3.2 エラー表示（role=alert の概要、aria-invalid / aria-describedby、入力値の保持）を Red → Green
  - _Requirements: 4.3, 4.4_

- [ ] 4. 仕上げ
- [ ] 4.1 `StockCardPresenter#expiry_label` / `#expiry_tone`（未使用）を削除する（コーディネーター指示）
- [ ] 4.2 トークン検査とフルスイートを Green にし、スコープを確認する
  - _Requirements: 5.1, 5.2_
