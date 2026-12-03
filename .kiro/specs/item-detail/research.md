# Research & Gap Analysis — item-detail

## Summary
- **Feature**: `item-detail`
- **Discovery Scope**: Extension（DB を読む最初の詳細画面。既存の共通フォーマッタとモデルのメソッドを使う）
- **Key Findings**:
  - `Item#total_quantity` と `Item#earliest_expires_on` は `stocks.loaded?` のときメモリ上で計算する（TICKET-021）。`Item.includes(stocks: ...)` で読み込めば、追加のクエリ無しでヘッダーを組み立てられる。`Item#low_stock?` は `total_quantity` を使うので、これも追加クエリ無し。
  - 共通フォーマッタは PR #39 で `app/presenters/quantity_label.rb`（`fractions: true` で `1 1/4` 表記）と `expiry_label.rb`（`text` / `tone` / `days_until`）に抽出済み。期限バッジの配色は `StocksHelper#expiry_badge_tone_classes(tone)` にある。
  - 場所の表記規則（「場所 / 箱」、未設定なら「場所未設定」、場所未設定でも箱があれば箱の場所を使う）は `StockCardPresenter#location_name` にあるが、private な `location` に依存していて、外から再利用しにくい。`StockCardPresenter` は Programmer C が TICKET-007 で編集中で、`url` 以外は触れない約束になっている。
  - `Item::CATEGORY_LABELS` にカテゴリの日本語ラベルがある。
  - ルートは `resources :stocks, only: %i[index show new]`。`stocks#show` のプレースホルダ（TICKET-004）と、そのテスト（`stocks_placeholder_test.rb` の show 部分、`stocks_controller_test.rb` のルーティング）を削除・更新する必要がある。
  - ホームのカードは `_expiring` / `_restock` / `_unstored` で `item_path: ->(x) { stock_path(x.id) }` を渡している。DemoSource の id（1〜5）は DB と無関係なので、`item_path(id)` にすると、空の DB では 404、シード済みの DB では無関係な品目に遷移する。
  - フィクスチャ（`test/fixtures/*.yml`）がある。牛乳は冷蔵庫に 0.25 本 + 1 本（期限 +2 日 / +7 日）、保存水は押し入れの防災ボックスに 12 本、ティッシュは期限なし、お米は在庫なし。詳細画面のテストにそのまま使える。ただし `test_helper` は `fixtures :all` を宣言していないので、テストクラスごとに宣言する。

---

## Requirement-to-Asset Map

| Req | 要件概要 | 既存資産 | ギャップ | 分類 |
|---|---|---|---|---|
| Req 1 | `/items/:id`、404、stocks#show 廃止 | stocks#show プレースホルダ | ItemsController、ルート、view を新設、プレースホルダを削除 | Missing |
| Req 2 | ヘッダー | `Item#total_quantity` / `earliest_expires_on` / `low_stock?`、`QuantityLabel`、`ExpiryLabel`、`CATEGORY_LABELS` | 表示用の presenter と view | Partial |
| Req 3 | 内訳の枠 | 場所表記の規則（StockCardPresenter 内） | 行の presenter、内訳 partial、空状態 | Partial |
| Req 4 | アクション領域 | なし | ボタン partial、data フック | Missing |
| Req 5 | リンクの整理 | ホームの `item_path` Proc、`StockCardPresenter#url` | 遷移先の変更、デモの id | Partial |
| Req 6 | N+1 なし | `includes` + loaded 分岐 | クエリ数テスト | Partial |
| Req 7 | トークン・a11y | `view_token_usage.rb`、`focus_ring_class` | items の view を検査対象に追加 | Partial |
| Req 9 | テスト | — | request / presenter / ルーティング | Missing |

---

## Implementation Approach Options

### 表示ロジックの置き場所
- **Option A: view で直接 Item を参照する**（`@item.total_quantity` など）。Pros: ファイルが少ない。Cons: ラベル変換と分岐が view に散らばり、単体テストしにくい。
- **Option B: `ItemDetailPresenter`（+ 内訳行の値）を新設する**（推奨）。Pros: ホーム（`HomeDashboard`）や一覧（`StockCardPresenter`）と同じ方針（steering の structure.md）。表示値を単体テストできる。TICKET-009 は行の集合を受け取ってまとめ直すだけで済む。

### 内訳行の場所ラベル
- **Option A: 行ごとに `StockCardPresenter.new(stock).location_name` を使う**。Pros: 規則を重複させない。Cons: 「カード」用の presenter に依存する。Programmer C の並行変更の影響を受ける。
- **Option B: 行の presenter に同じ規則を実装する**。Cons: 規則（数行）が重複する。
- **Option C: 規則を共通モジュール（例: `LocationLabel`）に抽出し、両方から使う**。Cons: `StockCardPresenter` の変更が必要で、`url` 以外は触らない約束に反する。
- → 当面は **Option B**。TICKET-007（PR #42）で文言だけが `LocationLabel::UNSET` に共通化されたため、行ではそれを使う。その後、レビューの指示を受け、「場所 / 箱」の連結規則とアイコンも `LocationLabel.name` / `.icon` に共通化した（Option C）。

### ホームのデモカードの遷移先
- **Option A: `item_path(demo_id)`**。Cons: 空の DB では 404、シード済みの DB では無関係な品目に遷移し、デモとして誤解を招く。TICKET-004 の「全リンクが 200」の保証も崩れる。
- **Option B: 一律 `/stocks`**。Pros: 壊れない。Cons: 実データ化した後も、カードの遷移先を変えるために view の修正が要る。
- **Option C: 「保存済みの Item を指す id があれば詳細、無ければ一覧」という規則にして、DemoSource の id を nil にする**（推奨）。Pros: 一覧カードの規則（保存済みなら詳細、そうでなければ `#`）と考え方が揃う。実データのデータソースが id を入れれば、view を変えずに詳細へ遷移する。デモでは一覧（200）に遷移する。Cons: TICKET-004 で入れたデモの id（1〜5）を nil に戻すので、テストの更新が必要。

## Risks & Mitigations
| リスク | 影響 | 対策 |
|---|---|---|
| `StockCardPresenter` の同時編集（TICKET-007） | マージ衝突 | 変更は `url` メソッドとそのテストだけにする。マージ順の調整のため報告する |
| ルーティングヘルパを presenter から使う | 依存の増加 | `Rails.application.routes.url_helpers` を `url` の中だけで使う |
| N+1 の回帰 | 性能 | 在庫を増やしてもクエリ数が変わらないことをテストする |
| `aria-disabled` のボタンが押せてしまう | 誤操作 | `type="button"`、form なし、JS なし。何も起きないことをテストで確認する |

## Design Review（validate-design）
- **判定: GO**
- **指摘 1（対応済み）**: ヘッダーの期限バッジは `StocksHelper#expiry_badge_tone_classes` を流用する。helper は `include_all_helpers`（既定 true）により items の view からも使える。配色規則を重複させないため、新しい helper は作らない。
- **指摘 2（対応済み）**: ホームの値オブジェクトの `id` を nil にすると、既存の `HomeDashboard` のテストに影響しうる。調べたところ、id を参照するのは `home_navigation_test` のカードのリンク先だけで、そこは更新対象に含めている。
- **指摘 3（許容）**: アクションボタンは `aria-disabled` なのでフォーカスできる。押しても何も起きないことは、`type="button"`、form 外、JS なしで担保する。TICKET-010 が有効化するときに、`aria-disabled` を外す。
- **強み**: 内訳の partial API（`rows:` + `row_partial:`）と `data-item-action` の契約により、後続チケットの変更点が局所化される。presenter のおかげで、表示値を DB なしの経路でも単体テストできる。

## Implementation Validation（validate-impl）
- **判定: GO**
- タスク: 15 / 15 完了
- テスト: 全体 553 runs / 1878 assertions（origin/master #45 への rebase、StockStatus への移行の後） / 0 failures / 0 errors
- 要件の追跡（すべて実装とテストに対応している）:
  - Req 1: `ItemsController`、ルーティング、items_controller_test
  - Req 2–3: `ItemDetailPresenter` / `BreakdownRow`、items/_header / _breakdown / _breakdown_row
  - Req 4: `ItemsHelper::ITEM_ACTIONS`、items/_actions
  - Req 5: `ItemsHelper#item_or_stocks_path`、`StockCardPresenter#url`、home_navigation_test
  - Req 6: クエリ数のテスト（request と presenter）
  - Req 7: items_token_usage_test、フォーカス枠とエスケープのテスト
- 設計との差分: なし
- 補足（Req 8.4）: `StocksController` から削除したのは show アクションのみで、index には触れていない。`stocks/_placeholder` はコメントだけを更新した。

## #45（TICKET-019 状態表示）への追従
- #45 で `StocksHelper#expiry_badge_tone_classes` が削除され、共通の `StockStatus`（期限 3 段階、在庫 在庫なし / 残りわずか / 十分）と `shared/_status_badge` に置き換わった。git 上はコンフリクトしないが、view が未定義のメソッドを呼ぶため、master と #44 を合わせると 13 errors になる。
- 対応:
  - ヘッダーの期限は `StockStatus.expiry_badge`、要補充の表示は `StockStatus.level_badge`（常に表示）に置き換えた。内訳行の期限も `StockStatus.expiry_badge` にした。描画はすべて `shared/_status_badge` で行う。
  - `ItemDetailPresenter` から独自の `expiry_label` / `expiry_tone` / `low_stock?` を、`BreakdownRow` から `expiry_label` / `expiry_tone` を削除した。
- `StockCardPresenter` は、#45 の `expiry_badge` / `level_badge` と、本 PR の `url` / `LocationLabel.name` / `.icon` が、どちらも残る形で rebase された（重複や衝突は無い）。
