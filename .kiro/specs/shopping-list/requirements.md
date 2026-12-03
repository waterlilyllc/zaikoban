# Requirements Document

## Project Description (Input)
TICKET-015 買い物リスト画面（GitHub Issue #22）。ShoppingListItem の実データから「未購入」「購入済み」の 2 セクションを表示する画面を新設する（購入済みは購入日時の新しい順・件数上限あり）。品名・数量（QuantityLabel 再利用）・紐づく Item の在庫情報・セクションごとの空状態を表示し、備蓄一覧画面と一貫したヘッダー（戻る）・ボトムナビを持つ。FIX HTML が無いため stock-list-fixed.html のスタイルと DesignTokens から導出し、トークンスキャンの対象に含める。N+1 を避けクエリ数テストで担保。タイトルは「買い物リスト - 在庫番」。チェック操作（TICKET-016）は見越すが実装しない。routes.rb の変更は 1 行、ナビ partial の変更は最小。feature name: shopping-list

## Introduction

本仕様は、在庫番の買い物リスト画面の基本構造（Issue #22: 未購入リスト / 購入済みリスト / レイアウト）を定める。product.md の「買い物時の『何が必要か』を即座に判断」を満たす画面であり、TICKET-021 の `ShoppingListItem`（`unpurchased` / `purchased` スコープ）の実データを表示する。チェックによる状態切替（TICKET-016）と他画面からの追加導線（TICKET-017）は後続チケットで行い、本チケットはそれらを載せられる表示構造までを提供する。

完了条件（Issue #22）: リストが表示される。

## Requirements

### Requirement 1: 画面とルーティング
**Objective:** 在庫番の利用者として、買い物リストを専用の画面で見たい、なぜなら買い物時に必要なものを一覧で確認するためである

#### Acceptance Criteria
1. When 利用者が `/shopping_list` に GET リクエストを送る, the Shopping List screen shall HTTP 200 で HTML を返す。
2. The Shopping List screen shall ページタイトルを「買い物リスト - 在庫番」とする。
3. The routing shall 買い物リスト画面の一覧表示のみを提供し、既存のルート（`/`, `/stocks`, `/up`）を維持する。
4. The Shopping List screen shall 後続チケット（チェック切替・追加）が同じリソースに操作を追加できる RESTful な名前で提供される。

### Requirement 2: 未購入セクション
**Objective:** 利用者として、まだ買っていないものを一目で見たい、なぜなら買い忘れを防ぐためである

#### Acceptance Criteria
1. The Shopping List screen shall 未購入の買い物項目を「未購入」セクションに、登録の古い順で表示する。
2. The Shopping List screen shall 未購入セクションの見出しに件数を表示する。
3. If 未購入の項目が 1 件も無い, then the Shopping List screen shall 未購入セクションに空状態のメッセージを表示する。

### Requirement 3: 購入済みセクション
**Objective:** 利用者として、最近買ったものを確認したい、なぜなら二重購入を防ぎ、補充の記録を振り返るためである

#### Acceptance Criteria
1. The Shopping List screen shall 購入済みの買い物項目を「購入済み」セクションに、購入日時の新しい順で表示する。
2. The Shopping List screen shall 購入済みセクションに表示する件数を最新 20 件までに制限する。
3. The Shopping List screen shall 各購入済み項目に購入日時（日本時間）を表示する。
4. If 購入済みの項目が 1 件も無い, then the Shopping List screen shall 購入済みセクションに空状態のメッセージを表示する。
5. The Shopping List screen shall 購入済み項目を未購入項目と視覚的に区別する（打ち消し線・控えめな配色など）。

### Requirement 4: 項目の表示内容
**Objective:** 利用者として、何をどれだけ買うかと、家にどれだけあるかを同時に知りたい、なぜなら店頭で購入数を判断するためである

#### Acceptance Criteria
1. The Shopping List screen shall 各項目に品名を表示する。
2. Where 項目に数量が設定されている, the Shopping List screen shall 数量を備蓄画面と同じ表記規則（端数の分数表記・単位付き）で表示する。
3. Where 項目が備蓄アイテムに紐づいている, the Shopping List screen shall そのアイテムの現在の在庫合計（単位付き）を表示する。
4. Where 紐づくアイテムが在庫少なめである, the Shopping List screen shall その旨を強調表示する。
5. Where 項目が備蓄アイテムに紐づいていない, the Shopping List screen shall 在庫情報を表示しない。
6. The Shopping List screen shall 各項目に、後続のチェック操作（TICKET-016）が対象項目を特定できる識別子と購入状態を持たせる。
7. The Shopping List screen shall 本チケットではチェック操作（状態切替）を提供しない。

### Requirement 5: レイアウトとナビゲーション
**Objective:** 利用者として、他の画面と同じ操作感で買い物リストを使いたい、なぜなら迷わず移動するためである

#### Acceptance Criteria
1. The Shopping List screen shall 備蓄一覧画面と同じ構成のヘッダー（ホームへ戻るリンク・中央の画面名）を持つ。
2. The Shopping List screen shall ボトムナビゲーションを持ち、買い物を現在のページとして示す（`aria-current="page"`）。
3. The Shopping List screen shall モバイル幅（`max-w-md`）で中央寄せのレイアウトとし、ボトムナビに内容が隠れない余白を持つ。
4. The Shopping List screen shall 配色・フォント・角丸にデザイントークン由来のクラスのみを用い、アイコンは icon ヘルパで描画する。
5. The view token usage test shall 買い物リスト画面の view をスキャン対象に含める。
6. The Shopping List screen shall 既存のホーム・備蓄一覧のナビゲーション partial を、新しい遷移先への href 追加以外で変更しない。

### Requirement 6: アクセシビリティ
**Objective:** スクリーンリーダー利用者として、セクションと項目の構造を理解したい、なぜなら視覚に頼らず買い物リストを確認するためである

#### Acceptance Criteria
1. The Shopping List screen shall 各セクションを見出し付きのセクションとして提供し、見出しとセクションを関連付ける。
2. The Shopping List screen shall 項目をリスト構造（`ul` / `li`）で提供する。
3. The Shopping List screen shall 装飾アイコンを支援技術から隠し、購入状態をテキストでも伝える。

### Requirement 7: 性能
**Objective:** 開発者として、項目数が増えても表示が遅くならないようにしたい、なぜなら N+1 クエリを防ぐためである

#### Acceptance Criteria
1. The Shopping List screen shall 項目数に比例して SQL クエリ数が増えない（項目数を変えてもクエリ数が一定である）。
2. The test suite shall クエリ数が項目数に依存しないことを自動テストで検証する。
