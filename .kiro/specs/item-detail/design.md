# Design Document — item-detail

## Overview

**Purpose**: 品目（Item）単位の詳細画面 `/items/:id` の骨格を作る。ヘッダー（品名・カテゴリ・合計量・最も近い期限・要補充）、内訳リストの枠、アクションボタン領域で構成する。

**Users**: 家庭の備蓄を管理する利用者。一覧やホームのカードから詳細を開き、品目の在庫状況を確認する。

**Impact**:
- DB を読む最初の画面になる。
- `stocks#show` のプレースホルダ（TICKET-004）を廃止する。
- 一覧カード（`StockCardPresenter#url`）とホームのカードの遷移先を整理する。

### Goals
- `ItemsController#show` を追加する。事前読み込み（`includes`）により、在庫の件数に関わらずクエリ数を一定にする。
- 表示値は `ItemDetailPresenter` に集約し、単体テストできるようにする。
- TICKET-009 / 010 / 017 が中身だけを差し込める partial API を用意する。

### Non-Goals
- 場所・箱ごとのまとめ表示（TICKET-009）
- 使う・補充・買い物に追加の動作（TICKET-010 / 017）
- Item の編集・削除・画像
- レイアウトの変更（Programmer B の担当）
- `StocksController#index` と一覧の view（Programmer C の担当）
- `StockCardPresenter` の `url` 以外の変更

## Architecture

### Existing Architecture Analysis
- presenter（`app/presenters/`）は、モデルや値から表示用の値を作り、view は locals だけで描画する（steering の structure.md）。
- 数量と期限の表記規則は、共通の `QuantityLabel` / `ExpiryLabel` に集約されている。期限・在庫の状態とバッジの見た目は、TICKET-019（#45）の `StockStatus` と `shared/_status_badge` に集約されている（`StocksHelper` は #45 で削除された）。
- `Item#total_quantity` / `#earliest_expires_on` / `#low_stock?` は、`stocks.loaded?` のときメモリ上で計算する。

### Architecture Pattern & Boundary Map

```mermaid
graph TB
  Route[GET /items/:id] --> Ctrl[ItemsController#show]
  Ctrl -->|includes stocks location box.location| Item[Item]
  Ctrl --> P[ItemDetailPresenter]
  P --> Row[ItemDetailPresenter::BreakdownRow]
  P --> QL[QuantityLabel]
  P --> EL[ExpiryLabel]
  Ctrl --> V[items/show.html.erb]
  V --> H[items/_header]
  V --> B[items/_breakdown]
  B --> R[items/_breakdown_row]
  V --> A[items/_actions]
  H --> SB[shared/_status_badge]
  P --> SS[StockStatus]
  A --> IH[ItemsHelper::ITEM_ACTIONS]
  Home[home/_expiring _restock _unstored] --> IH2[ItemsHelper#item_or_stocks_path]
  Card[StockCardPresenter#url] --> RH[url_helpers.item_path]
```

- **境界**:
  - controller は読み込みと 404 だけを担う。
  - presenter は表示値への変換を担う。
  - partial は locals だけで描画する。
- **TICKET-009 への拡張点**:
  - `_breakdown` は `rows:`（ダックタイピングの行の配列）と、任意の `row_partial:` を受け取る。009 は、まとめた行（例: 場所ごとのグループ）を作る presenter のメソッドと、行の partial を差し替えるだけでよい。
- **TICKET-010 / 017 への拡張点**:
  - アクションボタンは `data-item-action`（`use` / `restock` / `add_to_shopping_list`）と `data-item-id` を持つ。後続チケットは、Stimulus の controller、またはリンクやフォームへの置き換えで、動作を結び付ける。

### Technology Stack & Alignment

| Layer | Choice | Role | Notes |
|---|---|---|---|
| Controller | Rails 7.1 `ItemsController` | 読み込みと 404 | `find` が `RecordNotFound` を投げ、Rails が 404 にする |
| Presenter | PORO + `Data.define` | 表示値 | 既存の presenter と同じ方針 |
| View | ERB partial（locals のみ） | 描画 | デザイントークンと `icon` / `focus_ring_class` を使う |
| Test | Minitest（request / unit / 静的スキャン） | TDD | フィクスチャを使う |

新しい gem や JS は導入しない。

## System Flows

```mermaid
sequenceDiagram
  participant U as Browser
  participant C as ItemsController
  participant DB
  participant P as ItemDetailPresenter
  U->>C: GET /items/:id
  C->>DB: items WHERE id (1)
  alt not found
    C-->>U: 404
  else found
    C->>DB: stocks WHERE item_id (2)
    C->>DB: locations IN (3) / boxes IN (4) / box locations IN (5)
    C->>P: new(item, today)
    P-->>C: header values + rows（追加クエリ無し）
    C-->>U: 200 HTML
  end
```

クエリ数の上限は 5 本程度で、在庫の件数には依存しない。テストでは「在庫を増やしてもクエリ数が変わらない」ことを検証する。

## Requirements Traceability

| Req | 内容 | Components |
|---|---|---|
| 1.1, 1.4 | ルート | `config/routes.rb` |
| 1.2, 1.3 | 200 / 404 | ItemsController |
| 1.5 | タイトル | items/show |
| 2.1–2.7 | ヘッダー | ItemDetailPresenter, items/_header |
| 3.1–3.7 | 内訳 | BreakdownRow, items/_breakdown, _breakdown_row |
| 4.1–4.5 | アクション | ItemsHelper::ITEM_ACTIONS, items/_actions |
| 5.1 | 戻るリンク | items/show |
| 5.2 | 一覧カードのリンク | StockCardPresenter#url |
| 5.3–5.5 | ホームのカードのリンク | ItemsHelper#item_or_stocks_path, DemoSource, home partials |
| 6.1, 6.2 | N+1 なし | ItemsController, ItemDetailPresenter |
| 7.1–7.4 | トークン・a11y | 全 view, items_token_usage_test |
| 8.x | スコープ | 変更ファイルの限定 |
| 9.x | テスト | Testing Strategy |

## Components & Interface Contracts

| Component | Layer | Intent | Req |
|---|---|---|---|
| ItemsController | Controller | Item の読み込みと presenter の生成 | 1, 6 |
| ItemDetailPresenter | Presenter | ヘッダーの表示値と内訳行の生成 | 2, 3, 6 |
| ItemDetailPresenter::BreakdownRow | 値オブジェクト | 内訳 1 行の表示値 | 3 |
| ItemsHelper | Helper | アクション定義と、ホームのカードの遷移先 | 4, 5 |
| items/* views | View | 描画 | 1–5, 7 |
| StockCardPresenter#url | Presenter（1 メソッドのみ） | 一覧カードの遷移先 | 5.2 |

### ItemsController

```ruby
class ItemsController < ApplicationController
  # GET /items/:id
  # @item   [Item] stocks / location / box.location を事前読み込み済み
  # @detail [ItemDetailPresenter]
  def show; end
end
```

- 読み込みは `Item.includes(stocks: [:location, { box: :location }]).find(params[:id])` とする。
- 存在しない id では `ActiveRecord::RecordNotFound` が送出され、Rails の標準処理で 404 になる（test 環境は `show_exceptions = :rescuable`）。`params[:id]` が数字でなくても `find` は 404 になる。

### ItemDetailPresenter

```ruby
class ItemDetailPresenter
  NO_EXPIRY_LABEL = "期限なし"

  # @param item [Item] stocks をロード済みであること（未ロードでも動くがクエリが増える）
  # @param today [Date]
  def initialize(item, today: Date.current); end

  def id            # => Integer
  def name          # => String
  def category_label # => String  Item::CATEGORY_LABELS（未知の値は「その他」）
  def total_quantity_label # => String  QuantityLabel.call(item.total_quantity, item.unit, fractions: true)
  def expiry_badge  # => StockStatus::Badge, nil  StockStatus.expiry_badge(最も近い期限までの日数)。期限なしは nil（view は NO_EXPIRY_LABEL を出す）
  def level_badge   # => StockStatus::Badge  StockStatus.level_badge(total:, threshold:)（在庫なし / 残りわずか / 十分）
  def breakdown_rows # => Array<BreakdownRow>  期限の近い順。期限なしは最後、同順位は場所名、stock id の順
end
```

### ItemDetailPresenter::BreakdownRow

```ruby
BreakdownRow = Data.define(:stock_id, :location_name, :location_icon, :quantity_label, :expires_on, :expiry_badge)
# self.from(stock, unit:, today:) => BreakdownRow
```

- `location_name` / `location_icon`: 共通の `LocationLabel.name(stock)` / `LocationLabel.icon(stock)` を使う。`StockCardPresenter` も同じものを使う。
  - 名前は「場所 / 箱」、または場所だけの名前。どちらも無ければ `LocationLabel::UNSET`（「場所未設定」）。場所が nil で箱がある場合は、箱の所属場所を使う。
  - アイコンは場所の icon。無ければ `"location_on"`。
- `expiry_badge`: `StockStatus.expiry_badge` の値。期限なしの在庫では nil（行にはバッジを出さない）。

### ItemsHelper

```ruby
module ItemsHelper
  # 表示順。key は data-item-action の値（後続チケットとの契約）
  ITEM_ACTIONS = [
    { key: "use", label: "使う", icon: "remove" },              # TICKET-010
    { key: "restock", label: "補充", icon: "add" },             # TICKET-010
    { key: "add_to_shopping_list", label: "買い物に追加", icon: "add_shopping_cart" } # TICKET-017
  ].freeze

  # ホームのカードの遷移先: 保存済みの Item を指す id があれば詳細、無ければ一覧
  # @param item_id [Integer, nil]
  def item_or_stocks_path(item_id); end
end
```

### Views（partial API）

| ファイル | locals | 役割 |
|---|---|---|
| `items/show.html.erb` | `@detail` | `content_for :title`、ルート `data-testid="item-detail"`、戻るリンク、各 partial |
| `items/_header.html.erb` | `detail:` | h1 品名、カテゴリ、合計量、期限バッジと在庫状態バッジ（どちらも `shared/_status_badge`）。期限なしは「期限なし」のテキスト |
| `items/_breakdown.html.erb` | `rows:`, `row_partial: "items/breakdown_row"` | h2「内訳」、`ul` または空状態 `data-testid="item-breakdown-empty"` |
| `items/_breakdown_row.html.erb` | `row:` | `li data-testid="item-breakdown-row"`：場所アイコン＋場所名、数量、期限バッジ |
| `items/_actions.html.erb` | `item_id:`, `actions: ItemsHelper::ITEM_ACTIONS` | h2（視覚的に隠す）「操作」、3 ボタン、準備中の注記 |

**行の契約（TICKET-009 の拡張用）**: `_breakdown_row` が使うのは `location_name`, `location_icon`, `quantity_label`, `expiry_badge` だけである。009 は、同じメソッドを持つ値（例: 箱ごとの小計）を渡すか、`row_partial:` を差し替える。

**アクションボタンのマークアップ**:
```html
<button type="button" aria-disabled="true" aria-describedby="item-actions-note"
        data-item-action="use" data-item-id="1" class="... opacity-60 cursor-not-allowed">
```
- `disabled` 属性ではなく `aria-disabled` にする。フォーカスでき、スクリーンリーダーで存在と状態の両方を伝えられるからである。
- form 外の `type="button"` で、JS も無いので、押しても何も起きない。
- 準備中の注記 `<p id="item-actions-note">` で、テキストでも伝える。

### ホームのカードの遷移先（PM の問いへの回答）

**決定**: DemoSource の `id` を nil にし、ホームのカードは `item_or_stocks_path(x.id)` で遷移先を決める。デモでは `/stocks` に、実データ化後の保存済み Item では `/items/:id` に遷移する。

**理由**:
1. デモの id（1〜5）は DB と無関係である。`item_path(1)` にすると、空の DB では 404、シード済みの DB では無関係な品目（例: 「牛乳」のカードから「お米」の詳細）へ遷移する。後者は 404 より誤解を招く。
2. 一律 `/stocks` にすると、実データ化（ホームの本実装）のたびに view の修正が要る。規則をヘルパに置けば、データソースが id を入れるだけで詳細へ遷移するようになる。
3. 一覧カードの「保存済みなら詳細、それ以外は `#`」と同じ考え方（実在が確かなときだけ詳細へ遷移する）になる。
4. TICKET-004 の「ホームの全リンクが 200」の保証を維持できる。

値オブジェクトの `id` の意味を「保存済みの Item の id（無ければ nil）」に改め、コメントを更新する。

### StockCardPresenter#url（変更はこの 1 メソッドのみ）

```ruby
def url
  item = stock.item
  item&.persisted? ? Rails.application.routes.url_helpers.item_path(item) : DETAIL_URL_PLACEHOLDER
end
```

- `DummyStocks` の未保存の Stock は `#` のままになる。
- 定数 `DETAIL_URL_PLACEHOLDER` は残す（定数のコメントだけ更新する）。
- Programmer C の TICKET-007 とのマージ順の調整が必要（報告事項）。

## Data Models
新しいテーブルや変更は無い。既存の `items` / `stocks` / `locations` / `boxes` を読むだけである。

## Error Handling

| ケース | 挙動 |
|---|---|
| 存在しない id | 404（`RecordNotFound`） |
| 数字でない id（`/items/abc`） | 404 |
| 在庫 0 件 | 合計量は「0<単位>」、期限は「期限なし」、内訳は空状態、在庫状態は「在庫なし」を表示 |
| 単位 nil | 数量だけを表示（`QuantityLabel` の仕様） |
| 期限切れの在庫 | 「期限切れ」、配色は danger |
| 場所・箱が無い | 「場所未設定」、アイコンは `location_on` |
| `/stocks/1`（旧プレースホルダ） | ルートが無いので 404（廃止の確認） |

## Non-Functional Requirements

- **アクセシビリティ**:
  - 見出しは h1（品名）→ h2（内訳 / 操作）の順にする。
  - 戻るリンクはアイコンだけなので、`aria-label="備蓄一覧へ戻る"` を付ける。
  - 全リンクに `focus_ring_class` を付ける。ボタンにも同じフォーカス枠を付ける。
  - 状態（期限・在庫）は `shared/_status_badge` で、色とテキストの両方で示す。
  - アイコンは `aria-hidden`（`icon` ヘルパの既定）にする。
  - 合計量は `dl` / `dt` / `dd` で、ラベルと値を対応付ける。
- **性能**: クエリ数は在庫件数に依存しない（N+1 なし）。並び替えと集計はメモリ上で行う。
- **セキュリティ**:
  - 品名などは ERB の自動エスケープで出力し、`html_safe` / `raw` は使わない。
  - `find` には `params[:id]` をそのまま渡す（AR がバインドする）。
  - GET のみで、状態を変更しない。
- **デザイン**:
  - `stock-list-fixed.html` のカード表現（`bg-surface-container-lowest rounded-2xl p-4`）と期限バッジの配色を踏襲する。
  - トークンの静的スキャンを `app/views/items/**/*.erb` に適用する。

## Testing Strategy

- **Unit**:
  - `test/presenters/item_detail_presenter_test.rb`（フィクスチャ milk / water / rice / tissue）
    - 合計量 `1 1/4本`、カテゴリ「飲料」、期限バッジ（残り2日、:danger）、在庫状態バッジ（十分 / 残りわずか / 在庫なし）
    - 在庫 0 件のときの各値
    - 期限なしの扱い
    - 行の並び順と場所名（「押し入れ / 防災ボックス」、場所未設定）
    - 読み込み済みの item で追加クエリが無いこと
  - `test/helpers/items_helper_test.rb`: `item_or_stocks_path`、`ITEM_ACTIONS` の key
  - `test/presenters/stock_card_presenter_test.rb`: `url`（保存済み → `/items/:id`、未保存 → `#`）
- **Request**: `test/controllers/items_controller_test.rb`
  - 200、404（存在しない id と数字でない id）、タイトル
  - ヘッダー、内訳行、空状態、アクションの属性、戻るリンクとフォーカス枠
  - エスケープ
  - クエリ数が在庫件数に依存しないこと
- **Routing**: `test/controllers/stocks_controller_test.rb` を更新する（stocks は index / new のみ、items は show のみ、`/stocks/1` は 404）。`stocks_placeholder_test.rb` から show を削除する。
- **Home**: `home_navigation_test.rb` のカードのリンク先を `/stocks` に更新し、「全リンクが 200」は維持する。`ItemsHelper` に id があるときは `/items/:id` になることを、helper のテストで検証する。
- **Static**: `test/views/items_token_usage_test.rb`（min_files 5）
