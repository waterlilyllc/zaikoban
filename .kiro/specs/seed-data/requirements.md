# Requirements Document

## Project Description (Input)
TICKET-022 seedデータ（GitHub Issue #30）。デモ用 seed データ（Location/Box/Item/Stock/ShoppingListItem）を用意する。期限（期限切れ・2〜3日以内・1週間以内・遠い・なし）と数量（0・端数・しきい値以下・十分）のバリエーション、未購入/購入済みの買い物リストを含める。冪等（2 回実行しても同じデータ）、期限は Date.current 基準の相対日付、production では環境変数で明示許可しない限り実行拒否。ロジックは lib/demo_seed.rb に切り出し TDD で検証、db/seeds.rb は委譲のみ。View/Controller/Route/layout は変更しない。feature name: seed-data

## Introduction

本仕様は、在庫番のデモ・開発用サンプルデータを `bin/rails db:seed` で投入できるようにするための要件を定める。TICKET-021 で定義した 5 モデル（Location / Box / Item / Stock / ShoppingListItem）を前提とし、一覧（TICKET-005/006）・詳細/内訳（TICKET-008/009）・買い物リスト（TICKET-015〜017）・状態表示（TICKET-019）の画面が「データがある状態」で成立し、状態ごとの見た目の違いを確認できることを目的とする。

完了条件（Issue #30）: seed で画面が成立する。

## Requirements

### Requirement 1: 収納場所と箱のサンプル
**Objective:** デモ利用者として、実際の家庭に近い場所・箱の構成を見たい、なぜなら場所/箱による整理と内訳表示を確認するためである

#### Acceptance Criteria
1. When seed が実行される, the Demo Seed shall 家庭の収納場所（冷蔵庫・パントリー・洗面所・押し入れ）を作成する。
2. The Demo Seed shall 各場所に FIX UI と整合する Material Symbols のアイコン名を設定する（冷蔵庫は `kitchen`）。
3. When seed が実行される, the Demo Seed shall 場所に属する箱を複数作成する。

### Requirement 2: 備蓄アイテムと在庫のサンプル
**Objective:** デモ利用者として、日本の家庭で一般的な食品・日用品・飲料・防災用品を見たい、なぜなら一覧・カテゴリチップ・詳細画面を現実的なデータで確認するためである

#### Acceptance Criteria
1. When seed が実行される, the Demo Seed shall 日本語の現実的な品目名（例: 牛乳、お米、トイレットペーパー、保存水）で Item を作成する。
2. The Demo Seed shall FIX UI のカテゴリチップ（食品・日用品・飲料・防災）のすべてに 1 件以上の Item を含める。
3. The Demo Seed shall FIX UI のサンプルカード（牛乳・冷蔵庫・「1/4 残り」・「残り2日」）を再現する在庫を含める。
4. The Demo Seed shall 複数の場所に在庫を持つ Item（内訳が複数行になる品目）を 1 件以上含める。
5. The Demo Seed shall 箱に収納された在庫と、箱を指定しない在庫の両方を含める。

### Requirement 3: 期限のバリエーション
**Objective:** デモ利用者として、期限の状態ごとの表示を確認したい、なぜなら期限ラベル・状態表示（TICKET-019）の見た目を検証するためである

#### Acceptance Criteria
1. The Demo Seed shall 期限切れ（実行日より前）の在庫を 1 件以上含める。
2. The Demo Seed shall 実行日から 3 日以内に期限を迎える在庫を 1 件以上含める。
3. The Demo Seed shall 実行日の 4〜7 日後に期限を迎える在庫を 1 件以上含める。
4. The Demo Seed shall 実行日の 30 日より先に期限を迎える在庫を 1 件以上含める。
5. The Demo Seed shall 期限を持たない在庫を 1 件以上含める。
6. The Demo Seed shall 期限を実行日（`Date.current`）からの相対日数で決定する。

### Requirement 4: 数量・在庫状態のバリエーション
**Objective:** デモ利用者として、在庫量の状態ごとの表示を確認したい、なぜなら「在庫切れ」「少なめ」「十分」の判断表示を検証するためである

#### Acceptance Criteria
1. The Demo Seed shall 数量 0（使い切り）の在庫を 1 件以上含める。
2. The Demo Seed shall 端数（整数でない数量）の在庫を 1 件以上含める。
3. The Demo Seed shall 在庫少なめ（`Item#low_stock?` が true）の Item を 1 件以上含める。
4. The Demo Seed shall 在庫が十分（`Item#low_stock?` が false）の Item を 1 件以上含める。
5. The Demo Seed shall しきい値を設定した Item と設定しない Item の両方を含める。

### Requirement 5: 買い物リストのサンプル
**Objective:** デモ利用者として、買い物リストの未購入・購入済みを見たい、なぜなら買い物リスト画面とチェック操作を確認するためである

#### Acceptance Criteria
1. The Demo Seed shall 未購入の買い物リスト項目を 1 件以上含める。
2. The Demo Seed shall 購入済みの買い物リスト項目を 1 件以上含める。
3. The Demo Seed shall Item に紐づく買い物項目と、Item に紐づかない買い物項目の両方を含める。
4. The Demo Seed shall 在庫少なめの Item のうち少なくとも 1 件を未購入の買い物項目として含める。

### Requirement 6: 冪等性
**Objective:** 開発者として、seed を何度実行しても同じデータ状態になってほしい、なぜなら開発環境のリセットやデモ準備を安全に繰り返すためである

#### Acceptance Criteria
1. When seed が同じ日に 2 回以上実行される, the Demo Seed shall 各モデルの件数と属性値を 1 回目の実行後と同一に保つ。
2. When seed 定義のレコードが手動で変更された後に seed が再実行される, the Demo Seed shall そのレコードを seed 定義の値に戻す。
3. The Demo Seed shall seed 定義に含まれない既存レコードを削除・変更しない。
4. If seed の途中でエラーが発生する, then the Demo Seed shall それまでの変更をロールバックし、部分的なデータを残さない。

### Requirement 7: 実行環境の安全性
**Objective:** 運用者として、本番環境に誤ってデモデータが投入されることを防ぎたい、なぜなら実データを汚染しないためである

#### Acceptance Criteria
1. If production 環境で許可用の環境変数なしに seed が実行される, then the Demo Seed shall データを変更せずにエラーで終了し、許可方法を含むメッセージを表示する。
2. Where 許可用の環境変数（`ALLOW_DEMO_SEED=1`）が設定されている, the Demo Seed shall production 環境でも seed を実行する。
3. While development / test 環境である, the Demo Seed shall 環境変数なしで seed を実行する。
4. When seed が完了する, the Demo Seed shall 各モデルの件数を含む実行結果を返す（`db:seed` では標準出力に表示する）。

### Requirement 8: テスト容易性とスコープ
**Objective:** 開発者として、seed のロジックを自動テストで検証したい、なぜなら後続のモデル変更で seed が壊れたことを早期に検知するためである

#### Acceptance Criteria
1. The Demo Seed shall `db/seeds.rb` から呼び出される独立したローダーとして実装され、実行日と環境を外部から指定できる。
2. The test suite shall Requirement 1〜7 をローダー単位の自動テストで検証する。
3. The Demo Seed shall View / Controller / Route / layout を変更せず、スキーマ変更を伴わない。
