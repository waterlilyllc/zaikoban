# Requirements Document

## Project Description (Input)
TICKET-009 内訳表示（GitHub Issue #16）。アイテム詳細（/items/:id、TICKET-008）の内訳を、場所（Location）別、場所の中では箱（Box）別にまとめて表示する。各まとまりに小計（単位付き）を、各在庫に数量と期限バッジを表示する。場所・箱の無い在庫は「場所未設定」のまとまりとして最後に置く。まとめるロジックは presenter（ItemBreakdown）に置き、N+1 を起こさない。feature name: item-breakdown

## Introduction

本仕様は、アイテム詳細画面（TICKET-008）の内訳リストを、場所・箱ごとのまとまりで表示する機能を定義する。

利用者は品目を「どこに・どれだけ・いつまで」持っているかを場所単位で確認でき、取り出す場所や使う順番を判断できる。

TICKET-008 で設計した内訳の partial API（`rows:` / `row_partial:`）を使って拡張する。変更は items の view と presenter に限る。

## Requirements

### Requirement 1: 場所ごとのまとめ
**Objective:** 利用者として、品目の在庫を場所ごとに見たい、なぜならどこから取り出すかを判断するためである

#### Acceptance Criteria
1. When 品目に在庫がある, the 内訳 shall 在庫を場所ごとのまとまりに分けて表示する。
2. The 内訳 shall 場所のまとまりを場所名の順に並べる。
3. If 在庫の場所が未設定で、箱も無い, then the 内訳 shall その在庫を「場所未設定」のまとまりに入れ、最後に表示する。
4. If 在庫の場所が未設定でも箱がある, then the 内訳 shall 箱の所属場所のまとまりに入れる。
5. The 内訳 shall 各場所のまとまりに、場所名、場所のアイコン（未設定なら既定のアイコン）、小計（単位付き。端数は分数表記）を表示する。

### Requirement 2: 箱ごとのまとめ
**Objective:** 利用者として、場所の中のどの箱に入っているかを知りたい、なぜなら箱を開けずに中身を判断するためである

#### Acceptance Criteria
1. Where 場所のまとまりに箱に入った在庫がある, the 内訳 shall それらを箱ごとのまとまりに分け、場所のまとまりの中に表示する。
2. The 内訳 shall 箱のまとまりを箱名の順に並べる。
3. Where 場所のまとまりに箱に入っていない在庫がある, the 内訳 shall それらを箱のまとまりより前に、場所の直下に表示する。
4. The 内訳 shall 各箱のまとまりに、箱名と小計（単位付き）を表示する。

### Requirement 3: 在庫ごとの表示
**Objective:** 利用者として、在庫ごとの数量と期限を知りたい、なぜなら使う順番を決めるためである

#### Acceptance Criteria
1. The 内訳 shall まとまりの中の在庫ごとに、数量（単位付き）と期限の状態バッジ（共通の状態バッジ）を表示する。
2. If 在庫に期限が無い, then the 内訳 shall バッジの代わりに「期限なし」と表示する。
3. The 内訳 shall まとまりの中の在庫を期限の近い順に並べ、期限なしは最後にする（同順位は登録順）。
4. If 品目に在庫が 1 件も無い, then the 内訳 shall TICKET-008 と同じ空状態のメッセージを表示する。

### Requirement 4: アクセシビリティと構造
**Objective:** 支援技術の利用者として、まとまりの構造を把握したい、なぜなら場所と箱の関係を理解するためである

#### Acceptance Criteria
1. The 内訳 shall 場所のまとまりを、見出し（h3）でラベル付けされたセクションにする。
2. The 内訳 shall 箱のまとまりを、見出し（h4）でラベル付けされたセクションにする。
3. The 内訳 shall 在庫の並びをリスト要素で表現する。
4. The 内訳 shall アイコンを `icon` ヘルパで描画し、装飾として支援技術から隠す。
5. The 内訳 shall 小計を、文言（「小計」）と組み合わせて示す。
6. The 内訳 shall デザイントークンのクラスだけを使い、静的スキャンを通過する。

### Requirement 5: 性能
**Objective:** 開発者として、在庫や場所が増えてもクエリ数を一定に保ちたい、なぜなら表示速度を保つためである

#### Acceptance Criteria
1. The 内訳 shall 事前読み込み済みの在庫・場所・箱だけからまとまりを作り、追加のクエリを出さない。
2. When 在庫・場所・箱の件数が増える, the 詳細画面 shall 同じクエリ数で表示する。

### Requirement 6: テスト可能性とスコープ
**Objective:** 開発者として、まとめのロジックを網羅的にテストしたい、なぜなら並び順と小計の回帰を防ぐためである

#### Acceptance Criteria
1. The まとめのロジック shall view から独立した presenter として、単体テストで検証できる。対象は、複数の場所、複数の箱、箱の有無の混在、場所未設定、在庫 1 件、在庫なしである。
2. The Rails application shall 内訳の表示を request テストで検証できる。
3. The Rails application shall items の view・presenter と、その共通部品（`LocationLabel`）以外を変更しない（stocks の view・ルート・買い物リストは並行チケットの担当）。
