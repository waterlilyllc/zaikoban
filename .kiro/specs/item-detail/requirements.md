# Requirements Document

## Project Description (Input)
TICKET-008 詳細画面レイアウト（GitHub Issue #15）。アイテム（Item）単位の詳細画面 /items/:id を作る：ヘッダー情報（名前・カテゴリ・合計量・最も近い期限・要補充表示）、内訳リストの枠（TICKET-009 で拡張できる partial API、在庫なしの空表示）、アクションボタン領域（使う/補充/買い物に追加を data- フック付きの非活性プレースホルダで、実装は TICKET-010/017）。stocks#show プレースホルダは削除。ホームのデモカードと StockCardPresenter#url の詳細リンクを整理。N+1 なし。feature name: item-detail

## Introduction

本仕様は、在庫番（Zaikoban）のアイテム詳細画面の骨格を定義する。

PM の決定により、詳細画面は **Item 単位**とする。1 つの品目（例: 牛乳）について、合計量・最も近い期限・状態をヘッダーに表示し、その下に在庫（Stock）の内訳（場所 / 箱ごとの数量）を並べる。内訳の本格的な表示（場所・箱ごとのまとめ方）は TICKET-009、操作ボタンの実装は TICKET-010（使う・補充）と TICKET-017（買い物連携）で行う。本チケットでは、それらが中身だけを差し込めるように、画面の枠組みと部品の受け渡し方を決める。

あわせて、TICKET-004 で置いた `/stocks/:id` のプレースホルダを廃止し、既存のリンク（ホームのデモカード、備蓄一覧のカード）の行き先を整理する。

詳細画面の FIX HTML は無いため、`docs/ui/stock-list-fixed.html` の表現とデザイントークンを基準にする。

## Requirements

### Requirement 1: ルーティングと表示対象
**Objective:** 利用者として、品目ごとの詳細画面を開きたい、なぜならその品目の在庫状況をまとめて確認するためである

#### Acceptance Criteria
1. The Rails application shall アイテム詳細を `/items/:id` で公開し、Item については詳細表示（`show`）以外のルートを公開しない。
2. When 利用者が存在する Item の `/items/:id` を開く, the Rails application shall 200 で詳細画面を表示する。
3. If 指定した id の Item が存在しない, then the Rails application shall 404 で応答する。
4. The Rails application shall TICKET-004 で置いた `/stocks/:id` の詳細プレースホルダ（ルート・アクション・view）を廃止し、`/stocks/new` のプレースホルダは残す。
5. The 詳細画面 shall ページタイトルを「<品名> - 在庫番」にする。

### Requirement 2: ヘッダー情報
**Objective:** 利用者として、品目の状態をひと目で把握したい、なぜなら補充や消費の判断をすばやく行うためである

#### Acceptance Criteria
1. The 詳細画面 shall ヘッダーに品名を見出し（h1）として表示する。
2. The 詳細画面 shall カテゴリの日本語ラベル（例:「飲料」）を表示する。
3. The 詳細画面 shall 全在庫の合計量を単位付きで表示し、端数は備蓄一覧と同じ表記規則（例: `1 1/4本`）に従う。
4. Where 期限付きの在庫がある, the 詳細画面 shall 最も近い期限の残り日数ラベル（「期限切れ」「今日まで」「残りN日」）を、緊急度に応じた配色（備蓄一覧の期限バッジと同じ配色規則）で表示する。
5. Where 期限付きの在庫が無い, the 詳細画面 shall 期限の表示を「期限なし」とする。
6. The 詳細画面 shall 品目の在庫状態（在庫なし / 残りわずか / 十分）を、共通の状態ルール（TICKET-019 の `StockStatus`。「在庫なし」「残りわずか」は `Item#low_stock?` と一致する）で表示する。
7. The 詳細画面 shall 状態を色だけでなくテキストでも示す。

### Requirement 3: 内訳リストの枠
**Objective:** 利用者として、その品目がどこにどれだけあるかを知りたい、なぜなら取り出す場所や使う順番を決めるためである

#### Acceptance Criteria
1. The 詳細画面 shall 「内訳」の見出しを持つセクションを表示する。
2. When 品目に在庫がある, the 詳細画面 shall 在庫ごとに 1 行を、場所（箱があれば「場所 / 箱」）と数量（単位付き）で表示する。
3. Where 在庫に期限がある, the 詳細画面 shall その行に残り日数ラベルを表示する。
4. The 詳細画面 shall 内訳の行を期限の近い順（期限なしは最後）に並べる。
5. If 在庫の場所が未設定である, then the 詳細画面 shall 場所を「場所未設定」と表示する。
6. If 品目に在庫が 1 件も無い, then the 詳細画面 shall 内訳セクションに空状態のメッセージを表示する。
7. The 内訳の部品 shall 行のデータ（ダックタイピングの値）を受け取る形にし、TICKET-009 が場所・箱ごとのまとめ表示に拡張できるようにする。

### Requirement 4: アクションボタン領域
**Objective:** 利用者として、詳細画面から在庫を操作できる場所を知りたい、なぜなら今後の操作の入口を先に把握するためである

#### Acceptance Criteria
1. The 詳細画面 shall 「使う」「補充」「買い物に追加」の 3 つのボタンを表示する。
2. The アクションボタン shall まだ操作できないことを支援技術に伝える（`aria-disabled="true"`）とともに、見た目でも非活性と分かるようにする。
3. When 利用者がアクションボタンを押す, the 詳細画面 shall 画面遷移やフォーム送信を起こさない。
4. The アクションボタン shall 後続チケットが動作を結び付けるためのフック（操作の種類と Item の id を表す `data-` 属性）を持つ。
5. The 詳細画面 shall アクションがまだ準備中であることをテキストで示す。

### Requirement 5: ナビゲーションと既存リンクの整理
**Objective:** 利用者として、詳細画面と他の画面を行き来したい、なぜなら一覧と詳細を往復して確認するためである

#### Acceptance Criteria
1. The 詳細画面 shall 備蓄一覧（`/stocks`）へ戻るリンクを、アクセシブルな名前付きで表示する。
2. The 備蓄一覧のカード shall 対応する Item が保存済みならその詳細画面へリンクし、保存されていなければ従来どおり `#` にする。
3. The ホームのカード shall 保存済みの Item を指す識別子を持つ場合は詳細画面へ、持たない場合（デモデータ）は備蓄一覧へリンクする。
4. The ホームのデモデータ shall 実在しない Item を指す識別子を持たない（デモのカードが 404 や別の品目に遷移しないようにする）。
5. When ホームの全リンクを開く, the Rails application shall いずれも 200 で応答する（TICKET-004 の保証を維持する）。

### Requirement 6: 性能とデータアクセス
**Objective:** 開発者として、在庫の件数が増えても詳細画面のクエリ数が増えないようにしたい、なぜなら表示速度を保つためである

#### Acceptance Criteria
1. The 詳細画面 shall 在庫・場所・箱を事前に読み込み、在庫の件数に比例してクエリ数が増えない（N+1 が無い）ようにする。
2. The 詳細画面 shall 合計量・最も近い期限・内訳の並び替えを、読み込み済みのデータから計算する。

### Requirement 7: デザインとアクセシビリティ
**Objective:** 利用者として、他の画面と一貫した見た目と操作性で詳細を確認したい、なぜなら迷わず使えるようにするためである

#### Acceptance Criteria
1. The 詳細画面 shall デザイントークンのクラスと `icon` ヘルパだけを使い、直書き検出テストの対象に含まれて通過する。
2. The 詳細画面 shall リンクに `focus_ring_class` を付け、アイコンだけのリンクには `aria-label` を付ける。
3. The 詳細画面 shall 見出しの階層（h1 → h2）を保つ。
4. The 詳細画面 shall 品名などの文字列を HTML エスケープして出力する。

### Requirement 8: スコープ境界（除外事項）
**Objective:** プロジェクト管理者として、本チケットのスコープを明示したい、なぜなら並行チケットとの衝突を防ぐためである

#### Acceptance Criteria
1. The 詳細画面 shall 場所・箱ごとのまとめ表示を含まない（TICKET-009 のスコープ）。
2. The 詳細画面 shall 使う・補充・買い物に追加の動作を含まない（TICKET-010 / 017 のスコープ）。
3. The Rails application shall `StockCardPresenter` は `url` メソッド以外を変更しない（並行中の TICKET-007 との衝突を避ける）。
4. The Rails application shall `StocksController#index` と備蓄一覧の view を変更しない。
5. The Rails application shall レイアウトを変更しない。
6. The Rails application shall Item の編集・削除・画像を含まない。

### Requirement 9: テスト可能性（TDD 前提）
**Objective:** 開発者として、詳細画面とリンクの整理を自動テストで保証したい、なぜなら回帰を防ぐためである

#### Acceptance Criteria
1. The Rails application shall 詳細画面の 200 / 404、タイトル、ヘッダー情報、内訳、空状態、アクションボタン、戻るリンクを request テストで検証できる。
2. The Rails application shall 詳細画面のクエリ数が在庫の件数に依存しないことをテストで検証できる。
3. The Rails application shall 詳細画面の表示値（合計量、期限、要補充、内訳行）を presenter の単体テストで検証できる。
4. The Rails application shall ルートが Item の `show`、stocks の `index` / `new` のみであることをテストで検証できる。
5. The Rails application shall `StockCardPresenter#url` とホームのカードのリンク先をテストで検証できる。
