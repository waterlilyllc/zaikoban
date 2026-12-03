# Implementation Plan

> 進め方: **TDD 厳守**。各 sub-task は Red（失敗テスト先行）→ Green（マイグレーション + モデルの最小実装）→ Refactor の順に進める。変更範囲は `db/migrate` `db/schema.rb` `app/models` `test/models` `test/fixtures` と本 spec ディレクトリに限定する。

- [ ] 1. 収納場所（Location）を TDD で定義する
- [ ] 1.1 Location のモデルテストを Red で追加する
  - 名前必須・前後空白除去・名前一意・名前順スコープを検証するテストを追加する
  - テーブル・モデル未定義で失敗することを確認する（Red）
  - _Requirements: 3.1, 3.7_
- [ ] 1.2 locations テーブルと Location モデルを作成し Green にする
  - 名前（NOT NULL・UNIQUE）とアイコン名（任意）を持つテーブルを作成し、schema.rb を再生成する
  - fixtures（冷蔵庫・パントリー等）を用意する
  - _Requirements: 3.1, 3.7, 6.1, 6.2_

- [ ] 2. 箱（Box）を TDD で定義する
- [ ] 2.1 Box のモデルテストを Red で追加する
  - Location 必須・名前必須・同一 Location 内での名前一意・別 Location なら同名可・名前順スコープ・Box を持つ Location の削除拒否を検証する
  - _Requirements: 3.2, 3.3, 3.4, 3.6, 3.7_
- [ ] 2.2 boxes テーブルと Box モデル・Location との関連を作成し Green にする
  - location への外部キーと（location_id, name）の複合一意インデックスを設定する
  - Location 側に箱の関連（削除時は拒否）を追加する
  - _Requirements: 3.2, 3.3, 3.4, 3.6, 6.1, 6.2_

- [ ] 3. 備蓄アイテム（Item）の属性を TDD で定義する
- [ ] 3.1 Item の属性テストを Red で追加する
  - 名前必須・空白のみ不可・前後空白除去・名前一意・カテゴリ 5 値限定と不正値のバリデーションエラー・カテゴリ既定値「その他」・しきい値の負値拒否を検証する
  - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7_
- [ ] 3.2 items テーブルと Item モデルを作成し Green にする
  - 名前 UNIQUE、カテゴリ NOT NULL 既定値・インデックス、しきい値 CHECK を設定する
  - カテゴリの表示ラベル定数を用意する
  - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 6.1, 6.2, 6.3_

- [ ] 4. 在庫（Stock）を TDD で定義する
- [ ] 4.1 Stock のモデルテストを Red で追加する
  - Item 必須・数量必須・負数拒否・小数保持・場所/箱は任意・箱からの場所補完・箱と場所の不一致拒否を検証する
  - Item が複数 Stock を持つこと、Item 削除で Stock が削除されることを検証する
  - Stock を持つ Location / Box の削除拒否を検証する
  - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.7, 3.5_
- [ ] 4.2 stocks テーブルと Stock モデル・関連を作成し Green にする
  - item（ON DELETE CASCADE）・location・box への外部キー、数量 decimal(10,2) と CHECK、期限インデックスを設定する
  - Item / Location / Box に在庫の関連を追加する
  - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.7, 3.5, 6.1, 6.3_
- [ ] 4.3 期限スコープのテストを Red で追加し実装して Green にする
  - 指定日数以内（期限切れを含み、期限なしを除く）の抽出と、期限の近い順（期限なしは末尾）の並びを検証・実装する
  - _Requirements: 5.5_

- [ ] 5. Item の集計・状態判定を TDD で実装する
- [ ] 5.1 集計テストを Red で追加する
  - 合計量（0 件で 0・小数を含む合計・関連ロード済みでも同値）、直近期限（期限なしのみで nil）、在庫少なめ（しきい値あり/なし）を検証する
  - _Requirements: 5.1, 5.2, 5.3, 5.4_
- [ ] 5.2 集計メソッドを実装し Green にする
  - 関連ロード済みの場合はメモリ上で集計し、N+1 を避ける
  - _Requirements: 5.1, 5.2, 5.3, 5.4_

- [ ] 6. 買い物リスト（ShoppingListItem）を TDD で定義する
- [ ] 6.1 ShoppingListItem のモデルテストを Red で追加する
  - 名前必須・Item からの名前補完・数量 > 0・未購入/購入済みスコープ・購入済み化/未購入化・同一 Item の未購入重複拒否（購入済みなら再登録可）・Item 削除時の紐づけ解除を検証する
  - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8_
- [ ] 6.2 shopping_list_items テーブルとモデル・Item との関連を作成し Green にする
  - item への外部キー（ON DELETE SET NULL）、数量 CHECK、購入日時インデックス、未購入の部分一意インデックスを設定する
  - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 6.1, 6.2, 6.3_

- [ ] 7. DB 制約の検証とリファクタ
- [ ] 7.1 バリデーションを回避した書き込みで DB 制約が効くことを検証する
  - CHECK（数量負）・UNIQUE（名前重複・未購入重複）・NOT NULL を代表ケースで検証する
  - _Requirements: 6.1, 6.2_
- [ ] 7.2 リファクタと全体テスト・スキーマ整合確認
  - 重複する正規化処理などを整理し、全テストが Green であることを確認する
  - マイグレーションから再生成した schema.rb がコミット内容と一致することを確認する
  - View / Controller / Route / seed に差分が無いことを確認する
  - _Requirements: 6.3, 6.4, 6.5, 6.6_
