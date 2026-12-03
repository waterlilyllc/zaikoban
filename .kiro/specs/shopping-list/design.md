# Technical Design — shopping-list

## Overview

本設計は、買い物リスト画面 `/shopping_list` を新設し、`ShoppingListItem` の実データを「未購入」「購入済み」の 2 セクションで表示する。構成は備蓄一覧（TICKET-005/006）と同じ「Controller → Presenter → partial」とし、表記規則は `QuantityLabel` を再利用する。チェック操作（TICKET-016）は実装しないが、項目ごとに識別子と購入状態を DOM に持たせ、同じリソースへ `update` を追加するだけで載せられる構造にする。

**Purpose**: 買い物時に「何を・どれだけ買うか」「家にどれだけあるか」を即座に判断できるようにする。
**Users**: 在庫番の利用者、TICKET-016 / 017 の実装者。
**Impact**: routes.rb に 1 行、コントローラ・プレゼンタ・view 一式を新規追加。既存の view / ナビ partial は変更しない。

### Goals
- 未購入（登録順）・購入済み（新しい順・最新 20 件）の表示と、セクションごとの空状態
- 品名・数量（分数表記・単位）・紐づく Item の在庫合計と在庫少なめ強調
- 備蓄一覧と一貫したヘッダー / ボトムナビ、デザイントークンのみ、トークンスキャン対象
- 項目数に依存しないクエリ数

### Non-Goals
- チェックによる購入状態の切替（TICKET-016）、他画面からの追加導線（TICKET-017）
- 項目の追加・編集・削除フォーム
- 備蓄一覧のボトムナビへの導線追加（stocks には「買い物」スロットが無い。ナビ共通化は TICKET-023）。※ home の既存「買い物」スロットは、TICKET-004 マージ後にリンク化のみ実施
- 購入済みの「もっと見る」・ページング

## Architecture

### Existing Architecture Analysis
- `ShoppingListItem.unpurchased`（`created_at, id` 昇順）/ `.purchased`（`purchased_at, id` 降順）、`#purchased?`、`belongs_to :item, optional: true`。
- `Item#total_quantity` / `#low_stock?` は `stocks` ロード済みならメモリ集計（追加クエリなし）。
- `QuantityLabel.call(quantity, unit, fractions: true)`。
- 備蓄一覧の header / bottom_nav のクラス構成（`bg-surface-container-low sticky top-0` のヘッダー、`fixed bottom-0 rounded-t-2xl` のナビ）。

### Architecture Pattern & Boundary Map

```mermaid
flowchart LR
    R["routes.rb<br/>resources :shopping_list_items, only: :index, path: 'shopping_list'"] --> C["ShoppingListItemsController#index"]
    C -->|"unpurchased.includes(item: :stocks)"| M[(ShoppingListItem / Item / Stock)]
    C -->|"purchased.includes(item: :stocks).limit(20)"| M
    C --> P["ShoppingListItemPresenter"]
    P --> Q["QuantityLabel"]
    C --> V["shopping_list_items/index"]
    V --> H["_header"]
    V --> S["_section ×2"]
    S --> I["_item"]
    S --> E["空状態（_section 内）"]
    V --> N["_bottom_nav"]
```

**境界**: 本チケットが所有するのは `config/routes.rb` の 1 行、`app/controllers/shopping_list_items_controller.rb`、`app/presenters/shopping_list_item_presenter.rb`、`app/views/shopping_list_items/*`、対応するテスト。

### Routing の決定
`resources :shopping_list_items, only: :index, path: "shopping_list"` を採用する（research.md の比較）。

| 観点 | 内容 |
|---|---|
| URL | 利用者向けに短く意味の通る `/shopping_list` |
| リソース名 | モデル `ShoppingListItem` と一致（`ShoppingListItemsController`, `shopping_list_items_path`） |
| 後続との整合 | TICKET-016 は `only: [:index, :update]` で `PATCH /shopping_list/:id`、TICKET-017 は `:create` で `POST /shopping_list` を同じ行に追加するだけ |

### Technology Stack

| Layer | Choice | Role |
|---|---|---|
| Controller | Rails 7.1 ActionController | データ取得（eager load・上限） |
| Presenter | PORO（`app/presenters`） | 表示値（ラベル・状態）の生成 |
| View | ERB + Tailwind CDN + DesignTokens | 画面描画 |
| Test | Minitest（Integration / ActionView / PORO） | 振る舞い・構造・クエリ数 |

## System Flows

```mermaid
sequenceDiagram
    participant U as 利用者
    participant C as ShoppingListItemsController
    participant DB as PostgreSQL
    U->>C: GET /shopping_list
    C->>DB: 未購入（+ items, stocks を preload）
    C->>DB: 購入済み 最新 20 件（+ items, stocks を preload）
    C-->>U: index（未購入 / 購入済み / 空状態）
```
クエリ数は「各リスト 1 + items 1 + stocks 1」×2 の最大 6 件で、項目数に依存しない。

## Requirements Traceability

| Req | 手段 |
|---|---|
| 1.1, 1.3 | routes 1 行（only: :index）、`ShoppingListItemsController#index` |
| 1.2 | `content_for :title, "買い物リスト - 在庫番"` |
| 1.4 | `resources :shopping_list_items`（Routing の決定） |
| 2.1–2.3 | `@unpurchased` + `_section`（件数・空状態） |
| 3.1, 3.2 | `@purchased`（`purchased` スコープ + `limit(PURCHASED_LIMIT = 20)`） |
| 3.3 | `ShoppingListItemPresenter#purchased_at_label`（`Time.zone` = Tokyo） |
| 3.4 | `_section` の空状態 |
| 3.5 | `_item` の購入済みスタイル（`line-through text-on-surface-variant`） |
| 4.1–4.5 | Presenter: `name` / `quantity_label` / `stock_label` / `low_stock?` |
| 4.6 | `_item` の `id="shopping_list_item_<id>"`, `data-shopping-list-item-id`, `data-purchased` |
| 4.7 | 操作要素（button / form / checkbox）を置かない |
| 5.1–5.3 | `_header` / `_bottom_nav` / ルート要素の `max-w-md mx-auto pb-28` |
| 5.4, 5.5 | トークン由来クラス・`icon` ヘルパ、`test/views/shopping_list_items_token_usage_test.rb` |
| 5.6 | 既存ナビ partial を変更しない（差分確認） |
| 6.1–6.3 | `<section aria-labelledby>` + `<h2 id>`、`<ul>/<li>`、状態アイコン aria-hidden + `sr-only` テキスト |
| 7.1, 7.2 | `includes(item: :stocks)` + クエリ数テスト（2 件と 8 件で同数） |

## Components and Interfaces

### ShoppingListItemsController

```ruby
class ShoppingListItemsController < ApplicationController
  PURCHASED_LIMIT = 20

  # GET /shopping_list
  # @unpurchased [Array<ShoppingListItemPresenter>]
  # @purchased   [Array<ShoppingListItemPresenter>]  最新 PURCHASED_LIMIT 件
  def index; end
end
```

### ShoppingListItemPresenter（app/presenters/shopping_list_item_presenter.rb）

DB へ問い合わせず、渡された `ShoppingListItem` とロード済み関連のみから値を算出する（`StockCardPresenter` と同じ方針）。

| メソッド | 戻り値 | 内容 |
|---|---|---|
| `id` | Integer | 項目 ID（TICKET-016 の更新対象） |
| `name` | String | 品名 |
| `purchased?` | Boolean | 購入済みか |
| `status_label` | String | `"未購入"` / `"購入済み"`（支援技術向け） |
| `quantity_label` | String, nil | 数量（`QuantityLabel`、分数表記・紐づく Item の単位）。数量未設定なら nil |
| `linked?` | Boolean | Item に紐づくか |
| `stock_label` | String, nil | `"在庫 1/4本"`。未紐づけなら nil |
| `low_stock?` | Boolean | 紐づく Item が在庫少なめ。未紐づけなら false |
| `purchased_at_label` | String, nil | `"12/2 18:00 購入"`（日本時間）。未購入なら nil |

### Views（app/views/shopping_list_items/）

| partial | locals / 内容 |
|---|---|
| `index.html.erb` | タイトル、ルート `data-testid="shopping-list-root"`、header、2 セクション、bottom_nav |
| `_header.html.erb` | 戻る（`root_path`, `aria-label="戻る"`）、中央見出し「買い物リスト」 |
| `_section.html.erb` | `key`（`unpurchased` / `purchased`）, `title`, `entries`, `empty_message`, `count_label`（任意）。`<section aria-labelledby>`、`<ul>`、空状態 `data-testid="shopping-list-<key>-empty"` |
| `_item.html.erb` | `entry`（Presenter）。状態アイコン（未購入 `radio_button_unchecked` / 購入済み `check_circle` filled）+ `sr-only` 状態、品名、数量、在庫ラベル（少なめは `text-error` + 「少なめ」）、購入日時 |
| `_bottom_nav.html.erb` | ホーム（`root_path`）/ 備蓄（`stocks_path`）/ 買い物（現在、`aria-current="page"`）/ 設定（遷移先未定のため href なし）。home ナビのスロット構成に準拠し、stocks ナビのスタイルを踏襲 |

data 属性（TICKET-016 向け契約）:
- `li#shopping_list_item_<id>[data-testid="shopping-list-item"][data-shopping-list-item-id][data-purchased="true|false"]`
- 状態アイコンの要素に `data-shopping-list-item-status`（TICKET-016 でチェック UI に差し替える位置）

## Error Handling
- データ取得失敗（DB 例外）は Rails 既定の 500。項目の `item` が削除済み（nullify）でも `linked? == false` として表示する。
- 数量・在庫の nil は「表示しない」で吸収する。

## Testing Strategy
- **Routing / Controller**（`test/controllers/shopping_list_items_controller_test.rb`）: `/shopping_list` → `shopping_list_items#index`、index のみ、既存ルート維持、200 / HTML、タイトル、セクション順と並び順、購入済み 20 件上限、空状態、紐づけ有無の表示、クエリ数が件数に依存しない
- **Presenter**（`test/presenters/shopping_list_item_presenter_test.rb`）: 各メソッド（分数・単位・nil・JST 表記・少なめ）、DB 非アクセス
- **View**（`test/views/shopping_list_items_view_test.rb`）: section / aria-labelledby、ul/li、data 属性、状態アイコン aria-hidden + sr-only、購入済みスタイル、操作要素が無いこと、ナビの aria-current
- **Token scan**（`test/views/shopping_list_items_token_usage_test.rb`）

### TDD サイクル
1. ルーティング・コントローラ骨格 → 2. Presenter → 3. 画面構造（header / section / nav）→ 4. 項目表示・空状態 → 5. クエリ数 → 6. トークンスキャン・Refactor

## Security Considerations
- 表示値は ERB 自動エスケープ。利用者入力（品名）を `html_safe` にしない。
- 読み取り専用画面のため CSRF 対象のフォームなし（TICKET-016 で `button_to` 等を使えば Rails 既定の CSRF 保護が効く）。

## Performance & Scalability
- `includes(item: :stocks)` で固定 6 クエリ。購入済みは 20 件上限で表示量を抑える。
- 未購入は上限なし（家庭用途で数十件想定）。肥大化時はページングを検討。
