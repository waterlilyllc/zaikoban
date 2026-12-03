# Requirements Document

## Project Description (Input)
TICKET-005 備蓄一覧レイアウト（GitHub Issue #11）。docs/ui/stock-list-fixed.html を厳守した備蓄一覧画面の骨格（ヘッダー・検索バー・カテゴリチップ・リストコンテナ・カード partial・空状態配置・FAB・ボトムナビ）を /stocks に実装する。モデル未実装のため DB アクセス無しで描画。カード詳細(TICKET-006)・検索挙動(TICKET-007)・空状態磨き込み(TICKET-018)・ホーム導線(TICKET-004)はスコープ外。feature name: stock-list-layout

## Introduction

本仕様は、在庫番（Zaikoban）の備蓄一覧画面（`/stocks`）の骨格レイアウトを定義する。実装基準は `docs/ui/stock-list-fixed.html`（FIX HTML、MVP の UI 基準として固定）であり、その DOM 構造・見た目・アイコン・文言を厳守したうえで、Rails の view / partial 構造に分解する。

本チケットは以下の後続チケットの土台となるため、「骨格が壊れずに表示されること」「後続チケットが partial 単位で差し替え・拡張できること」を中心に要件化する。

- TICKET-006（カード詳細表示）
- TICKET-007（検索挙動）
- TICKET-018（空状態 UI の磨き込み）
- TICKET-004（ホームからの導線）
- TICKET-021（Item / Stock / Location モデル）

並行作業（TICKET-021 モデル）との衝突を避けるため、home 配下 view・DB・モデルには変更を加えない。TICKET-002（デザイントークン）のマージ後は、その規約（`DesignTokens` 由来クラスと `icon` ヘルパ）に従う。共通レイアウトはページ別タイトル対応の 1 行のみ変更する。

## Requirements

### Requirement 1: 備蓄一覧のルーティングとレスポンス
**Objective:** 在庫番の利用者として、`/stocks` にアクセスして備蓄一覧画面を開きたい、なぜなら備蓄全体を見渡すためである

#### Acceptance Criteria
1. The Rails application shall `GET /stocks` を `StocksController#index` に割り当てる。
2. When 利用者が `/stocks` に GET リクエストを送る, the Rails application shall HTTP ステータス 200 で HTML を応答する。
3. The Rails application shall `stocks_path` ヘルパーで `/stocks` を参照可能にする。
4. The Rails application shall 既存の `root "home#index"` と health check（`/up`）ルートを維持する。
5. The Rails application shall 備蓄一覧以外の stocks 系ルート（show / new / create / edit / update / destroy）を本チケットで追加しない。
6. While 備蓄のモデルが未実装である, the Stocks controller shall データベースへアクセスせずに一覧画面を描画する。

### Requirement 2: 画面骨格（FIX HTML 準拠のブロック構成）
**Objective:** 在庫番の利用者として、FIX HTML 通りの構成の一覧画面を見たい、なぜならデザイン基準どおりの UI で操作するためである

#### Acceptance Criteria
1. When 備蓄一覧画面がレンダリングされる, the Stock list view shall FIX HTML と同じ順序でヘッダー / 検索バー / カテゴリチップ / リストコンテナ / 追加ボタン（FAB）/ ボトムナビを描画する。
2. The Stock list view shall 各ブロックを `app/views/stocks/` 配下の partial に分割する。
3. The Stock list view shall 各ブロックの最外殻に安定した識別子（`data-testid`）を付与する。
4. The Stock list view shall FIX HTML の見た目・Material Symbols アイコン名・表示文言を維持し、色・フォントは FIX の値に対応するデザイントークン（`DesignTokens`）由来のクラスで表現する。
5. The Stock list view shall 共通レイアウト `app/views/layouts/application.html.erb` を使用し、レイアウトへの変更は `<title>` のページ別対応 1 行に限定する。
6. The Stock list view shall FIX HTML の `<body>` に付与されたクラス（背景色・文字色・フォント・下部余白など）を画面最外殻コンテナに適用する。
7. When 備蓄一覧画面がレンダリングされる, the application layout shall `content_for(:title)` で提供されたページタイトル「備蓄一覧 - 在庫番」を `<title>` に表示する。
8. If view がページタイトルを提供しない, then the application layout shall 既定のタイトル「在庫番 - ホーム」を表示する。

### Requirement 3: ヘッダー
**Objective:** 在庫番の利用者として、画面名と戻る操作を上部で確認したい、なぜなら現在地を把握しホームへ戻るためである

#### Acceptance Criteria
1. The Stock list view shall ヘッダー中央に見出し「備蓄」を `<h1>` として表示する。
2. The Stock list view shall ヘッダー左に `arrow_back` アイコンの戻る操作を配置する。
3. The Stock list view shall 戻る操作にアクセシブルネーム「戻る」を付与する。
4. While 画面をスクロールしている, the Stock list view shall ヘッダーを画面上部に固定表示（sticky）する。

### Requirement 4: 検索バー
**Objective:** 在庫番の利用者として、一覧上部に検索入力欄を見たい、なぜなら後続チケットで品目を絞り込むためである

#### Acceptance Criteria
1. The Stock list view shall 検索アイコンとプレースホルダ「何を探しますか？」を持つテキスト入力欄を表示する。
2. The Stock list view shall 検索入力欄にアクセシブルネーム（例: 「備蓄を検索」）を付与する。
3. The Stock list view shall 検索領域を検索ランドマーク（`role="search"`）として識別可能にする。
4. The Stock list view shall 本チケットでは入力に応じた絞り込み・送信処理を行わない（TICKET-007 のスコープ）。

### Requirement 5: カテゴリチップ
**Objective:** 在庫番の利用者として、カテゴリの切替チップを見たい、なぜなら後続チケットでカテゴリ絞り込みを行うためである

#### Acceptance Criteria
1. The Stock list view shall 「すべて」「食品」「日用品」「飲料」「防災」の 5 つのチップを FIX HTML の順で横並びに表示する。
2. The Stock list view shall 選択中のチップ（初期状態は「すべて」）を FIX HTML の選択スタイルで表示し、`aria-pressed="true"` を付与する。
3. The Stock list view shall 非選択のチップに `aria-pressed="false"` を付与する。
4. While チップが画面幅を超える, the Stock list view shall スクロールバーを表示せずに横スクロール可能とする。
5. The Stock list view shall 本チケットではチップ押下による絞り込みを行わない（TICKET-007 のスコープ）。

### Requirement 6: リストコンテナとカード partial
**Objective:** 開発者として、備蓄カードを partial として独立させたい、なぜなら後続チケットで詳細表示・非同期操作を差し込むためである

#### Acceptance Criteria
1. The Stock list view shall カード群を `<main>` 要素のリストコンテナに縦並びで配置する。
2. When 表示対象の備蓄が 1 件以上ある, the Stock list view shall 各備蓄を `stocks/_stock_card` partial でレンダリングする。
3. The Stock card partial shall FIX HTML のカード構造（画像 / 品名 / 保管場所 / 残量 / 期限バッジ / 「使った」ボタン）を再現する。
4. The Stock card partial shall カード全体を覆う詳細遷移用リンクを配置し、品名を含むアクセシブルネームを付与する。
5. The Stock card partial shall 「使った」ボタンを `type="button"` とし、将来の非同期連携用の識別属性を付与する。
6. The Stock card partial shall 「使った」ボタンをカード全体リンクより前面に配置し、ボタン押下がカード遷移と競合しないようにする。
7. The Stock card partial shall 備蓄データをモデルに依存しないダックタイピングのインターフェース（partial のローカル変数）で受け取る。
8. The Stock card partial shall 表示する文字列を ERB の既定エスケープを通して出力する。

### Requirement 7: 空状態の配置
**Objective:** 在庫番の利用者として、備蓄が無いときに空であることを把握したい、なぜなら次に何をすべきか迷わないためである

#### Acceptance Criteria
1. When 表示対象の備蓄が 0 件である, the Stock list view shall リストコンテナ内に空状態ブロックを表示する。
2. When 表示対象の備蓄が 1 件以上ある, the Stock list view shall 空状態ブロックを表示しない。
3. The Stock list view shall 空状態ブロックを `stocks/_empty_state` partial として配置する。
4. The Stock list view shall 空状態ブロックに状況を伝える文言を表示する。
5. The Stock list view shall 空状態の文言・イラスト・導線の磨き込みを本チケットで行わない（TICKET-018 のスコープ）。

### Requirement 8: 追加ボタン（FAB）とボトムナビ
**Objective:** 在庫番の利用者として、追加操作と画面切替を常に下部から行いたい、なぜなら片手操作で主要操作に到達するためである

#### Acceptance Criteria
1. The Stock list view shall 右下に `add` アイコンの追加ボタンを固定表示し、アクセシブルネーム「備蓄を追加」を付与する。
2. The Stock list view shall 画面下部に「ホーム」「備蓄一覧」「履歴」「設定」の 4 項目のボトムナビを固定表示する。
3. The Stock list view shall ボトムナビを `aria-label` 付きの `<nav>` 要素とする。
4. The Stock list view shall ボトムナビの「備蓄一覧」を現在地として `aria-current="page"` を付与し、FIX HTML の選択スタイルで表示する。
5. The Stock list view shall ボトムナビの「ホーム」を `/` へ、「備蓄一覧」を `/stocks` へリンクする。

### Requirement 9: 非機能（アクセシビリティ / パフォーマンス / セキュリティ / 表示）
**Objective:** 在庫番の利用者として、誰でも安全かつ快適に一覧を使いたい、なぜなら家庭内の誰もが使うアプリであるためである

#### Acceptance Criteria
1. The Stock list view shall アイコンのみの操作要素すべてにアクセシブルネームを付与し、装飾アイコンを支援技術から隠す。
2. The Stock list view shall `button` 要素すべてに明示的な `type` 属性を付与する。
3. The Stock list view shall カード群をコレクションレンダリングで描画し、件数に比例した partial 探索のオーバーヘッドを避ける。
4. The Stock list view shall 利用者入力・データ由来の文字列を `html_safe` / `raw` を使わずに出力する。
5. When ブラウザが幅 375px で表示する, the Stock list view shall 水平スクロールを発生させずに主要ブロックを表示する。
6. When ブラウザが幅 768px 以上で表示する, the Stock list view shall 画面を非表示にせず、中央寄せの幅制約内で表示する。

### Requirement 10: スコープ境界
**Objective:** プロジェクト管理者として、並行チケットとの衝突と重複を防ぎたい、なぜなら複数人で並行開発しているためである

#### Acceptance Criteria
1. The Rails application shall 本チケットで `app/views/home/`、`db/`、`app/models/` を変更せず、`app/views/layouts/` は `<title>` の 1 行のみ変更する。
2. The Rails application shall `lib/design_tokens.rb` へのトークン追加を本チケットで行わない（TICKET-002 のスコープ）。
3. The Stock list view shall 検索・カテゴリ絞り込み・「使った」の非同期処理・詳細画面遷移の実処理を含まない（TICKET-006 / 007 / 後続のスコープ）。

### Requirement 12: デザイントークンの順守
**Objective:** 開発者として、備蓄一覧の配色・フォント・アイコンをデザイントークンに統一したい、なぜなら画面間の一貫性と保守性を保つためである

#### Acceptance Criteria
1. The Stock list view shall 任意値の色指定（`[#...]`）、Tailwind 既定のグレー系パレット（`slate-*` 等）、`white` / `black` の色クラスを使用しない。
2. The Stock list view shall 任意値のフォント指定（`font-[...]`）を使用せず、`font-headline` / `font-label` / `font-body` を使用する。
3. The Stock list view shall Material Symbols を `icon` ヘルパ経由で描画し、`material-symbols-outlined` の直書きやインラインの `font-variation-settings` を使用しない。
4. Where 対応するトークンも同等の標準スケールも無いサイズ・影である, the Stock list view shall 任意値（例: `text-[10px]`、`shadow-[...]`）の使用を許容する。
5. The Rails application shall 1〜3 の違反を静的検査テストで検出する。

### Requirement 11: テスト可能性（TDD）
**Objective:** 開発者として、骨格を自動テストで保証したい、なぜなら後続チケットでの回帰を防ぐためである

#### Acceptance Criteria
1. The Rails application shall `GET /stocks` のルーティングと 200 応答を Minitest の統合テストで検証できる。
2. The Rails application shall 各ブロックの存在を `data-testid` で検証できる。
3. The Rails application shall カード partial を、モデル無しのテスト用オブジェクトでレンダリング検証できる。
4. The Rails application shall 空状態と 1 件以上の状態の出し分けを自動テストで検証できる。
