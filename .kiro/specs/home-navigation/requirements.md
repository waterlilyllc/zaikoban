# Requirements Document

## Project Description (Input)
TICKET-004 ホーム導線の仮接続（GitHub Issue #10）。ホームから各画面への主要導線（検索ボタン・セクションごとのすべて見る・在庫リストへ・カードタップ・FAB）を実リンクで接続する。遷移先は /stocks（一覧, 検索・絞り込みはヒントのパラメータのみ）、/stocks/:id（詳細プレースホルダ, TICKET-008 で置換）、/stocks/new（追加フォームのプレースホルダ, TICKET-011 で置換）。レイアウト・stock_card・StockCardPresenter は触らない。feature name: home-navigation

## Introduction

本仕様は、在庫番（Zaikoban）のホーム画面から他画面への主要導線を、実際に遷移できるリンクとして接続するための要件を定義する。

ホーム画面（TICKET-001 / 002 / 003）はデモデータを表示するが、リンクは一つも無い。遷移先のうち、実在するのは備蓄一覧（`/stocks`、TICKET-005）だけである。詳細画面（TICKET-008）と追加フォーム（TICKET-011）はまだ無い。また、一覧の検索（TICKET-007）と状態による絞り込み（TICKET-019）も実装されていない。

そこで本チケットでは、次のようにする。
- リンク先が 404 にならないよう、詳細と追加フォームに最小限のプレースホルダ画面を用意する。後続チケットで置き換える前提であることを明記する。
- 検索・絞り込みは「意図」をクエリパラメータで一覧に伝えるだけにとどめる。パラメータの契約は文書化して、後続チケットに引き継ぐ。

## Requirements

### Requirement 1: 検索ボタン
**Objective:** 利用者として、ホームから備蓄を探し始めたい、なぜなら目的の品をすぐ見つけるためである

#### Acceptance Criteria
1. The Home view shall ヘッダーに検索ボタンをリンクとして表示する。
2. When 利用者が検索ボタンを選択する, the Home view shall 備蓄一覧へ、検索を意図することを示すヒント（`focus=search`）付きで遷移させる。
3. The 検索ボタン shall アクセシブルな名前として「備蓄を検索」を持つ。
4. The Stock list shall 検索ヒントを受け取っても 200 で表示する（検索処理そのものは TICKET-007 で実装する）。

### Requirement 2: セクションの「すべて見る」
**Objective:** 利用者として、ホームの各セクションに入りきらない分も一覧で確認したい、なぜなら対応が必要な全件を把握するためである

#### Acceptance Criteria
1. The Home view shall 期限・補充・しまい待ちの各セクション見出しの横に「すべて見る」リンクを表示する。
2. When 利用者が「すべて見る」を選択する, the Home view shall 備蓄一覧へ、セクションに対応する絞り込みヒント（`filter=expiring` / `filter=restock` / `filter=unstored`）付きで遷移させる。
3. The 「すべて見る」リンク shall どのセクションのものかが分かるアクセシブルな名前（例:「期限が近いものをすべて見る」）を持つ。
4. While セクションのカードが 0 件である, the Home view shall 「すべて見る」リンクを表示し続ける（他の条件で該当がある可能性があるため）。
5. The Stock list shall 絞り込みヒントを受け取っても 200 で表示する（絞り込み処理は TICKET-007 / TICKET-019 で実装する）。

### Requirement 3: 在庫リストへ
**Objective:** 利用者として、ホームから備蓄の全体一覧へ移動したい、なぜなら全在庫を確認するためである

#### Acceptance Criteria
1. The Home view shall サマリー領域に「在庫リストへ」リンクを表示し、備蓄一覧（ヒントなし）へ遷移させる。
2. The Home view shall ボトムナビの「備蓄」項目を備蓄一覧へのリンクにする。
3. The Home view shall ボトムナビの「ホーム」項目に現在地（`aria-current="page"`）を示し続ける。

### Requirement 4: カードタップ
**Objective:** 利用者として、気になるカードをタップして詳細を見たい、なぜなら個別の在庫を確認・操作するためである

#### Acceptance Criteria
1. The Home view shall 期限・補充・しまい待ちの各カード全体を、詳細画面（`/stocks/:id`）へのリンクにする。
2. The Home Dashboard shall 各カードの表示データに、詳細画面へのリンクに使う識別子を含める。
3. The カードのリンク shall 品名を含むアクセシブルな名前を持つ。
4. When 利用者がカードのリンクを選択する, the Rails application shall 詳細のプレースホルダ画面を 200 で表示する。

### Requirement 5: FAB（追加）
**Objective:** 利用者として、ホームから新しい備蓄を追加し始めたい、なぜなら買ってきたものをすぐ登録するためである

#### Acceptance Criteria
1. The Home view shall 画面右下に追加用の FAB を、追加フォーム（`/stocks/new`）へのリンクとして表示する。
2. The FAB shall アクセシブルな名前として「備蓄を追加」を持つ。
3. The FAB shall ボトムナビと重ならない位置に表示する。
4. The Stock list shall 既存の FAB も同じ追加フォームへのリンクにする（両画面の FAB の挙動を揃える）。

### Requirement 6: 遷移先のプレースホルダ画面
**Objective:** 開発者として、まだ無い画面へのリンクを 404 にしたくない、なぜなら導線を先に確定させ、後続チケットで中身だけを置き換えるためである

#### Acceptance Criteria
1. The Rails application shall 備蓄の一覧・詳細・追加フォームのルート（`index` / `show` / `new`）だけを公開し、それ以外の操作（作成・更新・削除）は公開しない。
2. When 利用者が `/stocks/:id` を開く, the Rails application shall 「備蓄詳細」の見出し、準備中である旨、一覧へ戻るリンクを持つプレースホルダ画面を 200 で表示する。
3. When 利用者が `/stocks/new` を開く, the Rails application shall 「備蓄を追加」の見出し、準備中である旨、一覧へ戻るリンクを持つプレースホルダ画面を 200 で表示する。
4. The プレースホルダ画面 shall データベースを参照しない。
5. The プレースホルダ画面 shall ページごとのタイトル（例:「備蓄詳細 - 在庫番」）を設定する。
6. The プレースホルダ画面 shall 後続チケット（TICKET-008 / TICKET-011）で置き換える対象であることを、コード上のコメントで明示する。
7. The プレースホルダ画面 shall デザイントークンのクラスと `icon` ヘルパだけを使い、既存の直書き検出テストに通る。

### Requirement 7: リンクの意味とアクセシビリティ
**Objective:** キーボードや支援技術の利用者として、導線を他の利用者と同じように使いたい、なぜなら誰でも同じ操作で画面を移動できるようにするためである

#### Acceptance Criteria
1. The Home view shall すべての導線を、`href` を持つ実際のリンク（`<a>`）として実装する（ボタンや JavaScript による遷移にしない）。
2. When リンクがキーボードでフォーカスされる, the Home view shall フォーカスがはっきり見える枠線を表示する。
3. The Home view shall アイコンだけのリンク（検索・FAB）に、アクセシブルな名前を付ける。
4. The Home view shall リンクの中に別のボタンやリンクを入れ子にしない。

### Requirement 8: 遷移先の妥当性（テスト）
**Objective:** 開発者として、ホームのすべてのリンクが有効であることを自動テストで保証したい、なぜならリンク切れの回帰を防ぐためである

#### Acceptance Criteria
1. When request テストがホームの全リンクを順に開く, the Rails application shall いずれも 200 で応答する。
2. The Rails application shall 検索ボタン・「すべて見る」・在庫リストへ・カード・FAB のそれぞれのリンク先（パスとクエリ）をテストで検証できる。
3. The Rails application shall ルーティングが `index` / `show` / `new` のみであることをテストで検証できる。
4. When ホームを表示する, the Rails application shall データベースへのクエリを発行しない（TICKET-003 の保証を維持する）。

### Requirement 9: スコープ境界（除外事項）
**Objective:** プロジェクト管理者として、本チケットのスコープを明示したい、なぜなら並行チケットとの衝突を防ぐためである

#### Acceptance Criteria
1. The Rails application shall 検索や絞り込みの処理を実装しない（TICKET-007 / TICKET-019 のスコープ）。
2. The Rails application shall 詳細画面と追加フォームの中身を実装しない（TICKET-008 / TICKET-011 のスコープ）。
3. The Rails application shall レイアウト（`app/views/layouts/application.html.erb`）を変更しない。
4. The Rails application shall `app/views/stocks/_stock_card.html.erb` と `StockCardPresenter` を変更しない。
5. The Rails application shall `app/presenters/home_dashboard/*` は識別子の追加以外を変更しない。
6. The Home view shall 主要アクション（使う / 補充 / 買い物）、ボトムナビの「買い物」「設定」、通知ボタンの遷移を含まない（遷移先が未定のため。TICKET-010 / TICKET-015 などのスコープ）。
