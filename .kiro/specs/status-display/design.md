# Technical Design — status-display

## Overview
- **Purpose**: 期限と在庫の状態を、1 つの規則と 1 つの見た目（バッジ）でホームと一覧に表示する。あわせて、一覧で `filter` による絞り込みを提供する。
- **Impact**:
  - 新設
    - `app/presenters/stock_status.rb`
    - `app/queries/stock_filter.rb`
    - `app/views/shared/_status_badge.html.erb`
    - `app/views/stocks/_filter_status.html.erb`
  - 変更
    - `StockCardPresenter`（`url` 以外）
    - `HomeDashboard::ExpiringStock` / `RestockItem`（メソッドを追加）
    - `StocksController#index`
    - `stocks/_stock_card`・`_search_bar`・`_search_status`・`_no_results`・`index`
    - `home/_expiring`・`_restock`
  - 削除
    - `StocksHelper#expiry_badge_tone_classes`

### Non-Goals
- カテゴリチップの絞り込み、ホームのデータの実データ化（デモデータのまま）、ホームのサマリー件数の再計算、空状態の作り込み（TICKET-018）。

## Architecture
```mermaid
graph TB
    Status[StockStatus rules and STYLES]
    Expiry[ExpiryLabel]
    Badge[shared _status_badge]
    CardP[StockCardPresenter]
    HomeVO[HomeDashboard ExpiringStock RestockItem]
    Filter[StockFilter]
    Search[StockSearch]
    Ctl[StocksController index]

    Status --> Expiry
    CardP --> Status
    HomeVO --> Status
    Badge -->|renders| Status
    Ctl --> Search
    Ctl --> Filter
    Filter --> Expiry
    Filter --> Status
```

## Components and Interfaces

### StockStatus（`app/presenters/stock_status.rb`）
```ruby
module StockStatus
  Badge = Data.define(:kind, :tone, :text, :icon, :classes)  # kind: :expiry | :level

  LEVEL_TEXTS = { out: "在庫なし", low: "残りわずか", enough: "十分" }
  STYLES = {
    danger:  { classes: "bg-error-container text-on-error-container",          icon: "error" },
    warning: { classes: "bg-tertiary-fixed text-on-tertiary-fixed",            icon: "schedule" },
    normal:  { classes: "bg-surface-container-high text-on-surface-variant",   icon: "event" },
    out:     { classes: "bg-error-container text-on-error-container",          icon: "remove_shopping_cart" },
    low:     { classes: "bg-tertiary-fixed text-on-tertiary-fixed",            icon: "production_quantity_limits" },
    enough:  { classes: "bg-secondary-container text-on-secondary-container",  icon: "check_circle" }
  }

  def self.level(total:, threshold:)        -> :out | :low | :enough
  def self.needs_restock?(total:, threshold:) -> Boolean   # level が :out または :low
  def self.expiry_badge(days_left)          -> Badge | nil # ExpiryLabel.tone / text
  def self.level_badge(total:, threshold:)  -> Badge
  def self.style(tone)                      -> Hash        # 未知の tone は KeyError
end
```
- `level` の規則:
  - `total <= 0` → `:out`
  - `threshold` があって `total <= threshold` → `:low`
  - それ以外 → `:enough`
- 入力の `total` / `threshold` は Numeric（BigDecimal を含む）または nil。`total` が nil の場合は 0 として扱う。

### shared/_status_badge
- locals:
  - `badge`（`StockStatus::Badge`）
  - `testid`（任意）
  - `size`（`:sm` または `:md`。`:sm` は一覧カード用の `text-[10px]`、`:md` はホーム用の `text-xs`）
- 出力:
  - `<span data-testid=… data-kind=… data-tone=… class="inline-flex items-center gap-1 rounded-md px-2.5 py-1 font-bold tracking-wide #{classes}">`
  - 中身は `icon(badge.icon)`（`aria-hidden`）と文言。

### StockCardPresenter（変更。`url` は触らない）
- `initialize(stock, today: Date.current, item_total: nil)`。`item_total` が nil なら `stock.item.total_quantity`。
- 追加するメソッド:
  - `expiry_badge` → `StockStatus.expiry_badge(days_until_expiry)`
  - `level_badge` → `StockStatus.level_badge(total: item_total, threshold: item.low_stock_threshold)`
  - `show_level_badge?` → level が `:out` または `:low`
- 既存の `expiry_label` / `expiry_tone` は互換のため残す。

### HomeDashboard の値オブジェクト（追加のみ）
- `ExpiringStock#expiry_badge` → `StockStatus.expiry_badge(days_left)`
- `RestockItem#level_badge` → `StockStatus.level_badge(total: quantity, threshold:)`

### StockFilter（`app/queries/stock_filter.rb`）
```ruby
class StockFilter
  LABELS = { "expiring" => "期限が近いもの", "restock" => "補充が必要なもの", "unstored" => "しまい待ち" }
  def initialize(raw, today: Date.current)
  def key     -> String | nil   # 既知の値のみ
  def label   -> String | nil
  def active? -> Boolean
  def call(relation = Stock.all) -> Relation
end
```
- `expiring`: `relation.merge(Stock.expiring_within(ExpiryLabel::WARNING_DAYS, today:))`
- `restock`: `relation.where(item_id: restock_item_ids)`。`restock_item_ids` は items と stocks を left join して GROUP BY / HAVING で求めるサブクエリ（`low_stock?` と同じ条件）
- `unstored`: `relation.where(location_id: nil, box_id: nil)`

### StocksController#index
```ruby
today = Date.current
@search = StockSearch.new(params[:q])
@filter = StockFilter.new(params[:filter], today:)
stocks = @filter.call(@search.call(Stock.includes(:item, :location, box: :location).by_expiry)).to_a
totals = Stock.where(item_id: stocks.map(&:item_id).uniq).group(:item_id).sum(:quantity)
@stocks = stocks.map { |s| StockCardPresenter.new(s, today:, item_total: totals.fetch(s.item_id, 0)) }
@autofocus_search = params[:focus] == "search"
```

### View
| Partial | 変更 |
|---------|------|
| `_stock_card` | 期限バッジを `shared/status_badge`（`testid: "stock-card-expiry"`、`size: :sm`）に置き換える。`show_level_badge?` のときは在庫状態バッジ（`testid: "stock-card-level"`）を追加する。2 つのバッジは `ml-auto flex gap-1` の中に並べる |
| `_search_bar` | locals に `filter:`（key または nil）を追加。有効なら `hidden_field_tag :filter`。クリアリンクは `stocks_path(filter:)` |
| `_filter_status`（新規） | locals: `filter:`（StockFilter）、`query:`、`count:`。`div[role=status][data-testid=stock-filter-status]` の中に、チップ（`icon "filter_alt"` と「絞り込み: 期限が近いもの」）、件数、解除リンク（`aria-label="絞り込みを解除"`、`stocks_path(q:)`） |
| `_search_status` | 変更なし |
| `_no_results` | locals: `query:`（nil 可）、`filter_label:`（nil 可）、`clear_path:`。文言は、query があれば「「q」に一致する備蓄はありません」、なければ「「期限が近いもの」に一致する備蓄はありません」 |
| `index` | 空状態の分岐を `@search.active? \|\| @filter.active?` にする。`_filter_status` を `_search_status` の後に表示する |
| `home/_expiring` | `shared/status_badge`（`testid: "expiring-badge"`、`size: :md`） |
| `home/_restock` | 在庫状態バッジ（`testid: "restock-badge"`）を追加する |

## Error Handling
| 入力 | 対応 |
|------|------|
| `filter=unknown` / 空 / 配列 | 絞り込みなし。チップと hidden を出さない |
| `filter` と `q` の両方 | AND で絞り込む |
| `item_total` が無い（presenter を単体で使う場合） | `item.total_quantity` |
| 未知の tone | `KeyError`（プログラミングエラーとして扱う） |

## Testing Strategy
- **Unit `stock_status_test.rb`**:
  - level の境界（0 / 負 / nil、threshold が nil、total が threshold と等しい・超える・下回る、0.01）
  - `needs_restock?` と `Item#low_stock?` の一致（DB を使う）
  - バッジの文言・アイコン・クラス（全 tone）、期限なし → nil、未知の tone → `KeyError`
- **Unit `stock_filter_test.rb`**:
  - 正規化（未知 / 空 / 配列）
  - expiring の境界（-1、0、7、8、nil）
  - restock（threshold あり・なし、合計 0、複数の stock の合計）
  - unstored（場所あり・箱あり・どちらもなし）
  - 順序と includes の維持、`StockSearch` との併用
- **View `status_badge_test.rb`**: 属性、文言、アイコンの `aria-hidden`、サイズ
- **Presenter `stock_card_presenter_test.rb`**: `item_total` の受け渡し、`level_badge` / `show_level_badge?`、`expiry_badge`
- **Integration**:
  - `/stocks?filter=…`: 絞り込み、チップ、件数、解除リンクが q を保持すること、検索フォームの hidden、検索クリアが filter を保持すること、0 件時の空状態、未知の値、N+1
  - カードの在庫状態バッジ
  - ホームの期限バッジ 3 段階、ホームの補充バッジ
- **Static**: 共有のトークン検査（`shared/` を対象に追加）

## Security / Performance / A11y
- サブクエリはプレースホルダを使わない固定の SQL 断片のみで、利用者の入力を含まない。
- クエリ数は「stocks 1 本 + preload + 合計 1 本」で一定。件数を増やしてテストする。
- バッジは常に文言を含める（色とアイコンだけで状態を伝えない）。絞り込みチップは `role="status"`、解除リンクには aria-label を付ける。
