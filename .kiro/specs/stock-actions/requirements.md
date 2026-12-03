# Requirements Document

## Project Description (Input)
TICKET-010 アクション実装（使う・補充・買い物）（GitHub Issue #17）。在庫（Stock）1 件に対する「使う」（数量を減らす。既定 1、残りが 1 未満なら残り全部、任意で 0.25 などの量を指定、0 未満にしない）と「補充」（数量を増やす。既定 1）を実装する。アイテム詳細の内訳の在庫行と、備蓄一覧のカードの「使った」ボタンから操作する。「買い物に追加」は TICKET-017（#51）で実装済みのものを使う。feature name: stock-actions

## Introduction
本仕様は、在庫を「使う」「補充する」操作を定義する。

対象は品目（Item）ではなく、特定の在庫（Stock）である。どの場所・箱の、どの期限の在庫を操作するかを明示するためである。

操作の結果はトーストで知らせ、操作元の画面に戻る。

## Requirements

### Requirement 1: 使う（消費）
**Objective:** 利用者として、使った分だけ在庫を減らしたい、なぜなら残量を正しく保つためである

#### Acceptance Criteria
1. When 利用者が在庫の「使う」を量の指定なしで実行する, the Rails application shall その在庫の数量を 1 減らす。
2. If 在庫の残りが減らす量より少ない, then the Rails application shall 残り全部を使ったものとして数量を 0 にする（0 未満にしない）。
3. Where 量（例: 0.25）が指定された, the Rails application shall その量だけ減らす。
4. If 指定された量が正の数でない、または小数第 2 位より細かい, then the Rails application shall 数量を変えずに、量が不正である旨を知らせる。
5. If 在庫の数量がすでに 0 である, then the Rails application shall 数量を変えずに「もう残っていない」旨を警告として知らせる。
6. When 使う操作が成功する, the Rails application shall 「<品名>を<使った量>使いました（残り <残量>）」の通知を表示する（量は単位付き、分数表記）。
7. When 使った結果、品目が要補充の状態になる, the Rails application shall 通知に、在庫が少ないことと、買い物リストに追加できることを添える。

### Requirement 2: 補充
**Objective:** 利用者として、買い足した分だけ在庫を増やしたい、なぜなら残量を正しく保つためである

#### Acceptance Criteria
1. When 利用者が在庫の「補充」を量の指定なしで実行する, the Rails application shall その在庫の数量を 1 増やす。
2. Where 量が指定された, the Rails application shall その量だけ増やす（量の検証は 1.4 と同じ）。
3. If 補充後の数量が保存できる上限を超える, then the Rails application shall 数量を変えずに、その旨を知らせる。
4. When 補充操作が成功する, the Rails application shall 「<品名>を<量>補充しました（残り <残量>）」の通知を表示する。

### Requirement 3: 一貫性と安全性
**Objective:** 開発者として、同時操作でも数量が壊れないようにしたい、なぜなら在庫数の信頼性を保つためである

#### Acceptance Criteria
1. The Rails application shall 数量の読み取りと更新を行ロックの中で行い、同時に操作されても数量が 0 未満にならず、更新を取りこぼさない。
2. The Rails application shall 使う・補充を POST で受け付け、CSRF 対策を有効にする。
3. If 指定した在庫が存在しない, then the Rails application shall 404 で応答する。
4. When 操作が終わる, the Rails application shall 操作元の画面（同一ホストの Referer）へ 303 で戻り、分からなければその品目の詳細画面へ戻る。

### Requirement 4: アイテム詳細の UI
**Objective:** 利用者として、どの在庫を操作するかを選んで使う・補充したい、なぜなら場所や期限ごとに管理するためである

#### Acceptance Criteria
1. The アイテム詳細 shall 内訳の在庫行ごとに「使う」「補充」のボタンを表示する。
2. The ボタン shall 品名と場所（・箱）と数量を含むアクセシブルな名前を持ち、タップ領域を 44px 以上にする。
3. The アイテム詳細 shall ヘッダー下の操作領域から、対象の在庫が曖昧な「使う」「補充」を取り除き、「買い物に追加」（TICKET-017）だけを残す。
4. While 在庫の数量が 0 である, the 「使う」ボタン shall 非活性と分かる見た目と `aria-disabled` を持つ（押した場合は 1.5 の警告になる）。

### Requirement 5: 備蓄一覧の UI
**Objective:** 利用者として、一覧から使った在庫をすぐ減らしたい、なぜなら手間を減らすためである

#### Acceptance Criteria
1. The 備蓄一覧のカード shall 「使った」ボタンで、そのカードの在庫を 1 使う（1.1 / 1.2 と同じ規則）。
2. The 「使った」ボタン shall 品名と場所を含むアクセシブルな名前と、`data-stock-action="use"` を持つ。
3. If カードの在庫が保存されていない, then the 「使った」ボタン shall 何もしない（従来どおり type="button"）。

### Requirement 6: テストとスコープ
**Objective:** 開発者として、規則と境界を網羅的にテストしたい、なぜなら回帰を防ぐためである

#### Acceptance Criteria
1. The 増減の規則 shall サービス（`StockAdjustment`）として単体テストで検証できる。対象は既定量、端数、0 の境界、不正な量、上限、古いインスタンスからの操作である。
2. The Rails application shall 使う・補充の request テスト（成功、警告、404、戻り先、CSRF、トースト）を持つ。
3. The Rails application shall ルートの変更を stocks の行に限り、変更する view を内訳の在庫行、カードのボタン、詳細の操作領域に限る。
