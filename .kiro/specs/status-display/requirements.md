# Requirements Document

## Project Description (Input)
TICKET-019 状態表示UI（簡易）（GitHub Issue #27）。期限ラベルと在庫状態を表示し、状態に応じて見た目を変える。

コーディネーターの指示により、次の範囲で実装する。
- 共通の状態モデル `StockStatus` を作る。
  - 期限の緊急度は `ExpiryLabel.tone` を再利用する。
  - 在庫状態は「在庫なし / 残りわずか / 十分」の 3 段階とする。
- 状態から「配色（DesignTokens）+ アイコン + 文言」への対応を 1 か所にまとめ、再利用できるバッジ partial `shared/_status_badge` で表示する。
- 備蓄一覧のカードと、ホームのカードに適用する。ホームの期限表示もカードと同じ 3 段階にそろえる（PM 決定）。
- `/stocks` で `filter` パラメータ（`expiring` / `restock` / `unstored`）を解釈し、現在の絞り込み条件をチップで表示してクリアできるようにする。`q` と組み合わせられるようにする。

feature name: status-display

## Introduction
本仕様は、在庫の「状態」（期限の緊急度と在庫の残量）を画面間で一貫した規則・見た目で表示すること、そしてホームの「すべて見る」から一覧へ移ったときの絞り込み（`filter`）を定義する。

状態の判定規則は presenter 層のモジュールに集約し、view は判定を持たない。状態は色だけで伝えず、必ず文言を添える。

## Requirements

### Requirement 1: 期限の状態
**Objective:** 利用者として、期限の近さを一目で知りたい、なぜなら期限切れによる廃棄を防ぐためである
#### Acceptance Criteria
1. The StockStatus shall 期限までの日数から緊急度を `ExpiryLabel.tone` と同じ規則で判定する（期限切れ〜残り 3 日を `danger`、残り 4〜7 日を `warning`、それ以降を `normal`、期限なしは状態なし）。
2. The StockStatus shall 期限の状態の文言に `ExpiryLabel.text`（期限切れ / 今日まで / 残りN日）を使う。
3. If 期限が設定されていない, then the StockStatus shall 期限バッジを返さない（nil）。

### Requirement 2: 在庫の状態
**Objective:** 利用者として、品目の残量が足りているかを知りたい、なぜなら補充の判断をするためである
#### Acceptance Criteria
1. The StockStatus shall 在庫状態を品目単位で判定する。入力は品目の在庫数量の合計 `total` と補充の目安 `threshold`（任意）とする。
2. When `total` が 0 以下である, the StockStatus shall `out`（在庫なし）と判定する。
3. When `total` が 0 より大きく、`threshold` が設定されていて `total <= threshold` である, the StockStatus shall `low`（残りわずか）と判定する。
4. When 上記のどちらにも当たらない, the StockStatus shall `enough`（十分）と判定する。
5. The StockStatus shall `out` または `low` のとき「補充が必要」と判定し、その結果を `Item#low_stock?` と一致させる。

### Requirement 3: 状態バッジ
**Objective:** 利用者として、状態を色と文言とアイコンで確認したい、なぜなら色の見分けに頼らず理解するためである
#### Acceptance Criteria
1. The StockStatus shall 各状態（`danger` / `warning` / `normal` / `out` / `low` / `enough`）からデザイントークンの配色クラスとアイコンへの対応を 1 か所に定義する。
2. The status badge partial shall 文言を必ず表示し、アイコンは装飾として支援技術から隠す。
3. The status badge partial shall 状態の種類と値を `data-kind` / `data-tone` 属性で出力し、テストできるようにする。
4. The status badge partial shall デザイントークン規約（共有のトークン検査）に違反しない。
5. If 未知の状態が渡される, then the StockStatus shall エラーにする（`KeyError`）。

### Requirement 4: 備蓄一覧カードへの適用
**Objective:** 利用者として、一覧の各カードで期限と残量の状態を知りたい
#### Acceptance Criteria
1. The Stock card shall 期限バッジを共通のバッジ partial で表示し、カード独自の配色対応（`StocksHelper#expiry_badge_tone_classes`）を廃止する。
2. Where 品目の在庫状態が `out` または `low` である, the Stock card shall 在庫状態のバッジを表示する。
3. While 品目の在庫状態が `enough` である, the Stock card shall 在庫状態のバッジを表示しない（FIX の見た目を保つ）。
4. The Stocks controller shall 品目ごとの在庫合計を 1 回の集計クエリで求め、カードの件数に比例したクエリを発生させない。
5. The StockCardPresenter shall 本チケットで `url` メソッドを変更しない（TICKET-008 の担当範囲）。

### Requirement 5: ホームのカードへの適用
**Objective:** 利用者として、ホームと一覧で同じ状態が同じ見た目で表示されてほしい
#### Acceptance Criteria
1. The Home expiring card shall 期限バッジを共通のバッジ partial で表示し、一覧と同じ 3 段階の配色にする。
2. The Home restock card shall 在庫状態のバッジ（在庫なし / 残りわずか）を共通のバッジ partial で表示する。
3. The HomeDashboard value objects shall 既存の公開メソッド（`days_left_label` / `urgent?` など）を維持する。

### Requirement 6: 一覧の絞り込み（filter）
**Objective:** 利用者として、ホームの「すべて見る」から該当する在庫だけを一覧で見たい
#### Acceptance Criteria
1. When `filter=expiring` を受け取る, the Stock filter shall 期限が設定されていて、期限切れから残り `ExpiryLabel::WARNING_DAYS` 日以内の在庫だけを返す。
2. When `filter=restock` を受け取る, the Stock filter shall 補充が必要な品目（Requirement 2.5、`Item#low_stock?` と同じ条件）の在庫だけを返す。
3. When `filter=unstored` を受け取る, the Stock filter shall 場所も箱も設定されていない在庫だけを返す。
4. If `filter` が未知の値・空・文字列以外である, then the Stock filter shall 絞り込みを行わない。
5. The Stock filter shall 渡された relation の並び順と includes を維持し、`StockSearch` と組み合わせられる。
6. The Stock filter shall 絞り込みを 1 本の SQL の条件（サブクエリを含む）で表し、件数に比例したクエリを発生させない。

### Requirement 7: 絞り込み状態の UI
**Objective:** 利用者として、今どの条件で絞り込んでいるかを知り、解除したい
#### Acceptance Criteria
1. Where 有効な `filter` が指定されている, the Stock list view shall 条件名（期限が近いもの / 補充が必要なもの / しまい待ち）と件数を示すチップと、絞り込みを解除するリンクを表示する。
2. The filter clear link shall 検索語 `q` を保ったまま `filter` だけを外す。
3. Where 有効な `filter` が指定されている, the search form shall `filter` を hidden で保持し、検索しても絞り込みが外れないようにする。
4. Where 有効な `filter` が指定されている, the search clear link shall `filter` を保ったまま `q` だけを外す。
5. If 絞り込みの結果が 0 件である, then the Stock list view shall 条件に一致しない旨の空状態を表示する（「備蓄が無い」空状態とは区別する）。
6. The Stock list view shall 絞り込みのチップを `role="status"` の領域に置き、支援技術に件数を伝える。

### Requirement 8: スコープ
#### Acceptance Criteria
1. The Rails application shall 本チケットで `config/routes.rb`・layout・items と shopping の view・`StockCardPresenter#url` を変更しない。
2. The Rails application shall 状態の規則・絞り込みを単体テストで境界値まで検証する。
