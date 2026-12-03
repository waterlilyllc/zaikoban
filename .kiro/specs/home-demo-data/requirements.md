# Requirements Document

## Project Description (Input)
TICKET-003 ホームの仮データ表示（GitHub Issue #7）。固定のインメモリデモデータでホームを成立させる：サマリー件数、期限カード2件、補充カード2件、しまい待ちカード1件。DB を参照せず seeds も書かない。データソースは後で実モデル（Item/Stock 等）に差し替え可能な設計にする。DesignTokens クラスと icon ヘルパを使用。導線（TICKET-004）、seeds（TICKET-022）、stocks 画面・routes・レイアウト title（TICKET-005）はスコープ外。feature name: home-demo-data

## Introduction

本仕様は、在庫番（Zaikoban）のホーム画面（`/`）に固定のデモデータを表示し、デモとして成り立つ画面にするための要件を定義する。

TICKET-001（home-layout）ではホーム画面の骨格（ヘッダー / サマリー / 主要アクション / ボトムナビ）を作り、サマリーの件数は「—」のプレースホルダだった。TICKET-002（design-tokens）では配色・角丸・フォント・アイコンをトークン化した。TICKET-021（domain-models）では Item / Stock / Location / Box / ShoppingListItem モデルが追加されたが、データ投入（seeds, TICKET-022）は並行作業中である。

ホーム画面の FIX HTML は `<body>` が省略された形でしか提供されていない（Issue #3）。このため本チケットの「FIX 版相当」は、既存のホーム partial の構成と `docs/ui/stock-list-fixed.html` のカード表現（surface 系の背景・rounded-xl・Material Symbols・期限バッジ）を基準とする。

本チケットでは、DB を参照しないインメモリの固定データをホームに表示する。同時に、表示用データの供給元（データソース）を差し替え可能な境界として定義し、後続チケットで実モデルを使ったデータソースに置き換えられるようにする。

## 用語
- **期限カード**: 消費・賞味期限が近い在庫を示すカード
- **補充カード**: 在庫が目安数量を下回り補充が必要な品目を示すカード
- **しまい待ちカード**: 購入済みだが収納場所（場所 / 箱）が未設定の在庫を示すカード（ドメインモデル上は場所未設定の Stock に相当）

## Requirements

### Requirement 1: ホーム表示データの供給境界
**Objective:** 開発者として、ホームに表示するデータの供給元を差し替えられるようにしたい、なぜなら今回の固定データを後で実モデル由来のデータに置き換えるためである

#### Acceptance Criteria
1. The Home Dashboard shall サマリー件数・期限カード・補充カード・しまい待ちカードを、データソースから受け取った値で構成する。
2. The Home Dashboard shall データソースに求めるインターフェース（提供するメソッドと戻り値の形）を一つに定め、同じインターフェースを満たす別のデータソースに差し替えても view を変更せずに表示できるようにする。
3. The Home Dashboard shall view に対して、ActiveRecord オブジェクトではなく表示用の不変な値オブジェクトを渡す。
4. The HomeController shall 本チケットでは固定デモデータのデータソースを使ってホームを表示する。
5. The Home Dashboard shall 新たな gem を必要としない。

### Requirement 2: 固定デモデータ
**Objective:** デモの閲覧者として、意味の通る具体的な備蓄データがホームに表示されてほしい、なぜならアプリの使い方を画面から想像できるようにするためである

#### Acceptance Criteria
1. The Demo Data Source shall 期限カード用のデータを 2 件、補充カード用のデータを 2 件、しまい待ちカード用のデータを 1 件提供する。
2. The Demo Data Source shall 各データに品名・数量・単位を含める。
3. The Demo Data Source shall 期限データの期限日を基準日からの相対日数で定め、いつ表示しても「残りN日」が同じ値になるようにする。
4. The Demo Data Source shall 基準日（今日）を外部から指定できるようにし、テストで結果を固定できるようにする。
5. The Demo Data Source shall データベースへのクエリを発行しない。
6. The Demo Data Source shall seeds やフィクスチャなどのファイルに依存しない。

### Requirement 3: サマリー件数の表示
**Objective:** 利用者として、備蓄の状況を件数でひと目で把握したい、なぜなら対応が必要なものがあるかをすぐ判断するためである

#### Acceptance Criteria
1. When ホーム画面が表示される, the Home view shall サマリー領域に「在庫あり」「期限間近」「要補充」「しまい待ち」の 4 つの件数を表示する。
2. The Home view shall 件数をプレースホルダ（「—」）ではなくデータソースの値で表示する。
3. The Demo Data Source shall 「期限間近」「要補充」「しまい待ち」の件数を、それぞれ表示するカードの件数（2 / 2 / 1）と一致させる。
4. The Home view shall 各件数に、何の件数かを示すラベルを数値と並べて表示する。

### Requirement 4: 期限カード
**Objective:** 利用者として、期限が近い在庫を知りたい、なぜなら使い忘れや廃棄を防ぐためである

#### Acceptance Criteria
1. When ホーム画面が表示される, the Home view shall 「期限が近いもの」セクションに期限カードを期限の近い順に表示する。
2. The Home view shall 各期限カードに品名、数量（単位付き）、収納場所、残り日数のラベルを表示する。
3. The Home Dashboard shall 残り日数のラベルを、0 日のとき「今日まで」、負のとき「期限切れ」、それ以外は「残りN日」とする（`docs/ui/stock-list-fixed.html` の期限バッジ表記に合わせる）。
4. While 残り日数が 3 日以下である, the Home view shall その期限カードの残り日数ラベルを警告色（error 系トークン）で表示する。
5. While 残り日数が 4 日以上である, the Home view shall 残り日数ラベルを通常の注意色（tertiary 系トークン）で表示する。

### Requirement 5: 補充カード
**Objective:** 利用者として、補充が必要な品目を知りたい、なぜなら買い忘れを防ぐためである

#### Acceptance Criteria
1. When ホーム画面が表示される, the Home view shall 「補充が必要なもの」セクションに補充カードを表示する。
2. The Home view shall 各補充カードに品名、現在の数量（単位付き）、目安数量（単位付き）を表示する。

### Requirement 6: しまい待ちカード
**Objective:** 利用者として、買ってきたがまだ収納していない在庫を知りたい、なぜなら置き場所を決めて在庫を正しく管理するためである

#### Acceptance Criteria
1. When ホーム画面が表示される, the Home view shall 「しまい待ち」セクションにしまい待ちカードを表示する。
2. The Home view shall 各しまい待ちカードに品名、数量（単位付き）、収納場所が未設定であることを示す表示を含める。

### Requirement 7: 空の一覧とデータ異常への耐性
**Objective:** 開発者として、データソースを差し替えたあとに一覧が空でもホームが壊れないようにしたい、なぜなら実データでは 0 件が普通に起こるためである

#### Acceptance Criteria
1. If あるセクションのカードが 0 件である, then the Home view shall そのセクションに「該当するものはありません」という簡易メッセージを表示し、エラーにしない。
2. If 期限データに収納場所が無い, then the Home view shall 収納場所の代わりに「場所未設定」と表示する。
3. The Home view shall 品名などの文字列を HTML エスケープして出力する。

### Requirement 8: デザインとアクセシビリティ
**Objective:** 利用者として、既存のデザインと一貫したカードを見たい、なぜなら画面ごとの見た目のぶれを防ぐためである

#### Acceptance Criteria
1. The Home view shall カードの配色・角丸・フォントにデザイントークン由来のクラスのみを使用し、既存の直書き検出テスト（`test/views/home_token_usage_test.rb`）を通過する。
2. The Home view shall カード内のアイコンを `icon` ヘルパで描画する。
3. The Home view shall 各セクションに見出し（`h2`）を付け、カード一覧をリスト（`ul` / `li`）として構造化する。
4. The Home view shall 各セクションに `data-testid` を付与し、テストから識別できるようにする。
5. The Home view shall 色だけに頼らず、残り日数をテキストでも表示する。
6. The Home view shall 既存の `data-testid`（`home-root` / `home-header` / `home-summary` / `home-actions` / `home-bottom-nav`）と partial 構成を維持する。

### Requirement 9: スコープ境界（除外事項）
**Objective:** プロジェクト管理者として、本チケットのスコープを明示したい、なぜなら並行チケットとの衝突を防ぐためである

#### Acceptance Criteria
1. The Home view shall カードやサマリーからの画面遷移リンクを含まない（TICKET-004 のスコープ）。
2. The Rails application shall `db/seeds.rb` を変更しない（TICKET-022 のスコープ）。
3. The Rails application shall `app/views/stocks/*`、`config/routes.rb`、レイアウトの `<title>` を変更しない（TICKET-005 のスコープ）。
4. The Rails application shall モデル・マイグレーション（`app/models`, `db/`）を変更しない。
5. The Home view shall 本格的な空状態 UI（イラスト・リトライ導線など）を含まない（TICKET-018 のスコープ）。

### Requirement 10: テスト可能性（TDD 前提）
**Objective:** 開発者として、デモデータと表示内容を自動テストで検証したい、なぜなら回帰を防ぎ差し替え時の互換性を保証するためである

#### Acceptance Criteria
1. The Rails application shall デモデータソースの件数・内容・基準日による計算を単体テストで検証できる。
2. The Rails application shall Home Dashboard の並び順・残り日数ラベル・件数をデータソースのスタブを使った単体テストで検証できる。
3. When request テストが `GET /` を実行する, the Home view shall サマリー件数と各セクションのカード件数・内容をレスポンスに含める。
4. When request テストが `GET /` を実行する, the Rails application shall データベースへのクエリを発行しない（テストで検証する）。
5. The Rails application shall 追加テストを `test/` 配下の Rails 既定構成に配置する。
