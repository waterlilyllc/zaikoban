# Research & Gap Analysis — home-navigation

## Summary
- **Feature**: `home-navigation`
- **Discovery Scope**: Extension（ホーム画面にリンクを追加し、stocks のルートを拡張する）
- **Key Findings**:
  - ホーム（`app/views/home/*`）には `<a>` が一つも無い。TICKET-003 のテスト `home_demo_data_test.rb` の「ホーム本体にリンクが無い」は、このチケットで「全リンクが 200 を返す」検証に置き換える必要がある。
  - ホームのヘッダーには検索ボタンも FAB も無い。「在庫リストへ」のリンクも無い。ボトムナビの「備蓄」は `<li>` で、リンクではない。
  - `config/routes.rb` は `resources :stocks, only: :index` だけ。`stocks_controller_test.rb` に「index のみがルーティングされている」というテストがあるので、`show` / `new` を足すとこのテストを更新する必要がある。
  - 一覧の FAB（`app/views/stocks/_fab.html.erb`）は `<button type="button">` で遷移しない。テスト「FAB is a labelled add button」が `button` を前提にしている。
  - 一覧のボトムナビは、すでに `root_path` / `stocks_path` へのリンクになっている（TICKET-005）。
  - 値オブジェクト（`ExpiringStock` / `RestockItem` / `UnstoredStock`）には識別子が無い。カードからリンクするには `id` の追加が必要。`Data.define` のメンバーを増やすと、コンストラクタの呼び出し（DemoSource と各テスト）にも `id:` が必要になる。
  - フォーカス表示のスタイルは、まだどの view にも無い（`focus-visible:` は未使用）。Tailwind の既定と CDN の preflight だと、`<a>` のフォーカス枠はブラウザの既定に任される。
  - 並行作業との境界: レイアウト（Programmer B のトースト）、`_stock_card.html.erb` と `StockCardPresenter`（Programmer C）、`app/presenters/home_dashboard/*` の整形処理の抽出（Programmer C）。

---

## Requirement-to-Asset Map

| Req | 要件概要 | 既存資産 | ギャップ | 分類 |
|---|---|---|---|---|
| Req 1 | 検索ボタン | ヘッダー（通知ボタンのみ） | 検索リンクを追加 | Missing |
| Req 2 | すべて見る | `_section` レイアウト partial | 見出し行にリンクを追加、セクションごとのヒント | Missing |
| Req 3 | 在庫リストへ / ボトムナビ | サマリー、`_bottom_nav`（`li`） | リンクを追加、「備蓄」をリンク化 | Missing |
| Req 4 | カードタップ | カードは `li > article` | カードをリンクで包む、値オブジェクトに id | Missing |
| Req 5 | FAB | 一覧には `button` の FAB | ホームに FAB を追加、一覧の FAB をリンク化 | Partial |
| Req 6 | プレースホルダ画面 | `StocksController#index` | `show` / `new` のアクション・view・ルート | Missing |
| Req 7 | リンクの意味・a11y | `icon` ヘルパは aria-hidden | フォーカス枠のスタイル | Missing |
| Req 8 | テスト | request テスト | 全リンク巡回テスト、ルーティングのテスト更新 | Partial |
| Req 9 | スコープ境界 | — | 確認のみ | Covered |

---

## Implementation Approach Options

### カードのリンク化
- **Option A: カード全体を `<a>` で包む**（`li > a > article`）。Pros: 意味が単純で、カードのどこを押しても遷移する。アクセシブルな名前はカード内のテキスト（品名・日数など）になる。Cons: リンク内に見出し（h3）を入れることになる（HTML5 では許可されている）。
- **Option B: 一覧カードと同じ「透明な絶対配置リンク」方式**（`_stock_card` のパターン）。Pros: 一覧と見た目の作りが揃う。Cons: リンクのテキストが空になるので `aria-label` が要り、日数などの情報が支援技術から読めなくなる。重なり順（z-index）の管理も必要。
- → ホームのカードにはボタンが無いので、**Option A** が単純で、アクセシビリティ上も有利。

### 識別子の持たせ方
- **Option A: 値オブジェクトに `id` メンバーを追加**し、view で `stock_path(card.id)` を組み立てる。Pros: URL の生成を view（ルーティングヘルパ）に任せられ、presenter が routes に依存しない。Cons: 既存のコンストラクタ呼び出しの修正が必要。
- **Option B: 値オブジェクトに `url` を持たせる**。Pros: view が単純になる。Cons: presenter / データソースがルーティングに依存する。
- → **Option A**。コーディネーターからの指示（「id/url フィールドの追加のみ」）にも合う。

### フォーカス枠
- **Option A: リンクごとに `focus-visible:` クラスを並べる**。Cons: 重複が多く、付け忘れが起きやすい。
- **Option B: `DesignTokensHelper` に共通のクラス文字列（`focus_ring_class`）を用意する**。Pros: 一箇所で管理でき、一覧画面などでも再利用できる。トークンの色（`outline-primary`）を使う。
- → **Option B**。

### 遷移先のヒント
- 検索: `stocks_path(focus: "search")`。絞り込み: `stocks_path(filter: "expiring" | "restock" | "unstored")`。一覧側ではまだパラメータを解釈しない（200 を返すだけ）。契約は design.md に書いて TICKET-007 / 019 に引き継ぐ。

## Risks & Mitigations
| リスク | 影響 | 対策 |
|---|---|---|
| `Data.define` に `id` を足すと既存の呼び出しが壊れる | テスト失敗 | 呼び出し箇所（DemoSource と自分のテスト）をすべて同時に更新する。Programmer C の抽出作業とは、id の追加だけに留めて衝突を最小にする |
| ルート追加で stocks のテストが失敗する | 回帰 | 「index のみ」のテストを「index / show / new のみ」に更新する |
| 一覧の FAB をリンク化すると TICKET-005 のテストと衝突 | テスト失敗 | テストを `a[href=/stocks/new]` の検証に更新する（_fab は Programmer C の担当範囲外） |
| デモの id が実データの id と一致しない | 誤った詳細を開く | 現在の詳細はプレースホルダで DB を参照しないので問題にならない。実データ化の際に値オブジェクトの id を実レコードの id にする |
| 固定配置の FAB がボトムナビと重なる | 操作不能 | `bottom-24` で、ボトムナビの上に置く |

---

## Design Review（validate-design, 2026-12-03）

### Review Summary
通常のリンク遷移、最小限のプレースホルダ、パラメータ契約の文書化という構成で、並行チケットとの境界（レイアウト、stock_card、presenter の整形処理）も守れている。以下を反映したうえで **GO** と判断した。

### Critical Issues
1. **FAB が最後のカードを隠す**: 固定配置の FAB（`bottom-24`）とボトムナビが、スクロールの末尾で「しまい待ち」カードの右端に重なる。→ `home-root` の下余白を `pb-40` に広げることを design.md に追記した。
2. **一覧の FAB の変更が TICKET-005 の範囲に触れる**: `stocks/_fab.html.erb` は Programmer C の担当（`_stock_card` / `StockCardPresenter`）の外だが、TICKET-005 で作られたファイル。→ 変更は `button` → `link_to` の 1 要素に限り、対応するテストの更新とあわせて PR に明記する。
3. **`/stocks/:id` が任意の文字列で 200 を返す**: プレースホルダは DB も `params[:id]` も使わないので、実害はない。→ TICKET-008 で `RecordNotFound` → 404 にする想定を Error Handling に記載済み。TICKET-008 の実装を縛らないよう、ルートの制約（`id: /\d+/`）は追加しない。

### Design Strengths
- カードを `a > article` で包み、カード内のテキストをそのままアクセシブルな名前にしている。日数などの情報も支援技術に伝わる。
- 「ホームの全リンクを開いて 200」の巡回テストで、今後リンクを追加したときのリンク切れも自動で検出できる。

### Decision
**GO** — タスク分解へ進む。

---

## Implementation Validation（validate-impl, 2026-12-03）

- **タスク**: 4 major / 9 sub-task すべて `[x]`
- **テスト**: `bin/rails test` → 333 runs, 1250 assertions, 0 failures, 0 errors, 0 skips（PR #38 / #39 のマージ後の master にリベース済み。リグレッションなし）
- **要件トレーサビリティ**:
  - Req 1–5, 7 → `test/controllers/home_navigation_test.rb`（リンク先とクエリ、アクセシブルな名前、全リンクの 200 巡回、フォーカス枠、入れ子禁止、0 件時の「すべて見る」）
  - Req 5.4, 6 → `stocks_controller_test.rb`（ルートが index / show / new のみ、一覧 FAB のリンク化）、`stocks_placeholder_test.rb`（200、タイトル、見出し、戻るリンク、SQL 0 件、id を表示しない、フォーカス枠）
  - Req 4.2 → presenter テスト（値オブジェクトの id、DemoSource の id 1〜5）
  - Req 8.4 → `home_demo_data_test.rb`（SQL 0 件を維持）
  - Req 9 → 差分で確認した（レイアウト、`_stock_card`、`StockCardPresenter`、`home_dashboard/*` の整形処理は変更なし。presenter の変更は id の追加のみ）
- **設計整合**: design.md の Components と一致する。`_section` のカードリンク先は、設計の「`stock_path(card.id)` を直接」から、`item_path`（Proc）の local に変えた。補充カードの遷移先（Item か Stock か）が TICKET-008 で変わっても、`_section` を触らずに済むようにするため（Warning・軽微）
- **未対応（引き継ぎ）**: `StockCardPresenter#url` は "#" のまま。詳細ルートは用意したので、TICKET-008 で永続化済みの Stock に対してだけ `stock_path` を返すよう配線する
- **Warning**: キーボードでのフォーカス移動と 375px での FAB 位置の目視確認は未実施（PR で依頼する）
- **Decision**: **GO**
