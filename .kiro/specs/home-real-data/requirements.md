# Requirements Document

## Project Description (Input)
TICKET-025 ホームの実データ化（GitHub Issue #52）。HomeDashboard::DatabaseSource を実装し、既存のデータソース契約（summary / expiring_stocks / restock_items / unstored_stocks）を DB から満たす。HomeController を切り替え、DemoSource は実行経路から外す（削除）。件数は StockFilter（expiring / restock / unstored）を再利用し、ホームの件数と「すべて見る」の絞り込み一覧の件数が常に一致する。カードは件数制限（期限 2・補充 2・しまい待ち 1）、実 id で詳細へ遷移、補充カードの in_shopping_list は unpurchased_item_ids で一括判定。データ量に依らない一定のクエリ数、空 DB でも空状態で描画。feature name: home-real-data

## Introduction

TICKET-003 のホーム画面は、固定のデモデータ（`HomeDashboard::DemoSource`）を表示している。本仕様では、同じデータソース契約を DB（Item / Stock / ShoppingListItem）から満たす実データのソースに置き換え、ホームが利用者の実際の備蓄を表すようにする。サマリーの件数は、各セクションの「すべて見る」で開く絞り込み済みの備蓄一覧（TICKET-019 の StockFilter）と同じ条件で数え、両者が食い違わないようにする。

### 用語
- **在庫行**: 備蓄一覧の 1 枚のカードに対応する Stock 1 件。
- **期限間近**: 期限切れから残り 7 日（ExpiryLabel::WARNING_DAYS）までの在庫行。期限なしは含まない。
- **要補充**: 品目の在庫合計が 0、または補充目安以下である品目（Item#low_stock? と同じ規則）の在庫行。
- **しまい待ち**: 場所も箱も未設定の在庫行。
- **在庫あり**: 在庫合計が 0 より大きい品目。

完了条件（Issue #52）: ホームが DB の実データで表示され、件数と絞り込み一覧が一致する。

## Requirements

### Requirement 1: 実データのソースへの切り替え
**Objective:** 在庫番の利用者として、ホームで自分の実際の備蓄の状況を見たい、なぜなら固定のデモ表示では判断に使えないためである

#### Acceptance Criteria
1. When 利用者がホームを開く, the Home screen shall DB の品目・在庫・買い物リストから作った表示データを表示する。
2. The Home screen shall 実行時に固定のデモデータを使わない。
3. The Home data source shall 既存のデータソース契約（サマリー・期限カード・補充カード・しまい待ちカード）を満たし、ホームの view を変更せずに使えるようにする。

### Requirement 2: サマリーの件数
**Objective:** 利用者として、ホームの件数と「すべて見る」で開く一覧の件数が一致してほしい、なぜなら数字を信頼して行動するためである

#### Acceptance Criteria
1. The Home screen shall 「在庫あり」に、在庫合計が 0 より大きい品目の数を表示する。
2. The Home screen shall 「期限間近」に、期限間近で絞り込んだ備蓄一覧と同じ件数を表示する。
3. The Home screen shall 「要補充」に、要補充で絞り込んだ備蓄一覧と同じ件数を表示する。
4. The Home screen shall 「しまい待ち」に、しまい待ちで絞り込んだ備蓄一覧と同じ件数を表示する。
5. The Home screen shall 件数を、カードの表示件数の上限とは無関係に、条件に当てはまる総数として表示する。

### Requirement 3: 期限が近いもののカード
**Objective:** 利用者として、期限が迫っているものをホームで先に確認したい

#### Acceptance Criteria
1. The Home screen shall 期限間近の在庫行のうち、期限の近い順に最大 2 件をカードで表示する（期限切れを含む）。
2. The Home screen shall 各カードに品名・数量（品目の単位）・場所（未設定なら「場所未設定」）・期限の状態を表示する。
3. When 利用者がカードを選ぶ, the Home screen shall その品目の詳細画面へ遷移させる。

### Requirement 4: 補充が必要なもののカード
**Objective:** 利用者として、補充が必要な品目をホームで把握し、そのまま買い物リストに追加したい

#### Acceptance Criteria
1. The Home screen shall 要補充で絞り込んだ備蓄一覧に現れる品目のうち、在庫合計の少ない順（同じなら品名順）に最大 2 品目をカードで表示する。
2. The Home screen shall 各カードに品名・在庫合計・補充目安（未設定なら 0）を品目の単位で表示する。
3. The Home screen shall 各カードに、その品目が買い物リストに未購入で入っているかを反映する（追加済みなら追加済みの状態を表示する）。
4. When 利用者がカードを選ぶ, the Home screen shall その品目の詳細画面へ遷移させる。

### Requirement 5: しまい待ちのカード
**Objective:** 利用者として、まだしまっていないものを思い出したい

#### Acceptance Criteria
1. The Home screen shall しまい待ちの在庫行のうち、登録の新しい順に最大 1 件をカードで表示する。
2. The Home screen shall カードに品名・数量（品目の単位）・「場所未設定」を表示する。
3. When 利用者がカードを選ぶ, the Home screen shall その品目の詳細画面へ遷移させる。

### Requirement 6: 空の状態と性能
**Objective:** 運用者として、データが無くても多くてもホームが安定して表示されてほしい

#### Acceptance Criteria
1. While 品目・在庫が 1 件も無い, the Home screen shall エラーにならず、件数 0 と各セクションの空状態を表示する。
2. The Home screen shall 品目・在庫・買い物リストの件数に依らない一定のクエリ数で表示する。
3. The Home data source shall 期限の基準日を受け取れ、日付に依存するテストを固定できるようにする。
