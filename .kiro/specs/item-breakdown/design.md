# Design Document — item-breakdown

## Overview
**Purpose**: アイテム詳細の内訳を「場所 → 箱 → 在庫」の階層でまとめ、まとまりごとに小計を、在庫ごとに数量と期限を表示する。

**Users**: 品目をどこに・どれだけ・いつまで持っているかを確認する利用者。

**Impact**: TICKET-008 の平坦な内訳行（`breakdown_rows` / `BreakdownRow` / `_breakdown_row`）を、まとまり（`breakdown_groups`）に置き換える。外枠の `_breakdown` partial の API（`rows:` / `row_partial:`）は変えない。

### Goals
- まとめのロジックを `ItemBreakdown`（PORO）に置き、DB なしで網羅的に単体テストできるようにする。
- 追加のクエリは出さない（事前読み込みの範囲で完結する）。
- 見出しとセクション（h3 / h4、`aria-labelledby`）とリストで、構造が伝わるようにする。

### Non-Goals
- 在庫ごとの操作（使う・補充。TICKET-010）
- 場所・箱の編集、並び順の手動設定
- stocks の view・ルート、買い物リスト（並行チケット）

## Architecture

```mermaid
graph TB
  C[ItemsController#show includes stocks location box.location] --> P[ItemDetailPresenter]
  P -->|breakdown_groups| B[ItemBreakdown]
  B --> LG[ItemBreakdown::LocationGroup]
  LG --> BG[ItemBreakdown::BoxGroup]
  LG --> SE[ItemBreakdown::StockEntry]
  BG --> SE
  B --> LL[LocationLabel.location_of / UNSET / DEFAULT_ICON]
  B --> QL[QuantityLabel]
  B --> SS[StockStatus.expiry_badge]
  V[items/show] --> BR[items/_breakdown rows: groups, row_partial: items/breakdown_location]
  BR --> BL[items/_breakdown_location]
  BL --> BS[items/_breakdown_stock]
  BL --> BB[items/_breakdown_box]
  BB --> BS
  BS --> SB[shared/_status_badge]
```

- `_breakdown` は TICKET-008 で設計した拡張点で、外枠（h2「内訳」、空状態、`ul`）をそのまま使う。行として `LocationGroup` を渡し、行 partial を `items/breakdown_location` に差し替える。
- `LocationLabel.location_of` を公開し、場所の決定規則（場所が無ければ箱の所属場所）を `LocationLabel.name` / `.icon` と共有する。

## Components & Interface Contracts

### ItemBreakdown（`app/presenters/item_breakdown.rb`）

```ruby
class ItemBreakdown
  # @param stocks [Enumerable<Stock>] location / box（box.location）読み込み済み
  # @param unit [String, nil] 品目の単位
  # @param today [Date]
  def initialize(stocks, unit:, today: Date.current); end

  # @return [Array<LocationGroup>] 場所名の順（同名は id 順）。場所未設定は最後
  def groups; end

  def empty?; end
end
```

値オブジェクト（`Data.define`）:

| 型 | 属性 | 備考 |
|---|---|---|
| `LocationGroup` | `key` String（`"<id>"` / `"unset"`）, `name` String, `icon` String, `subtotal_label` String, `stocks` Array<StockEntry>, `boxes` Array<BoxGroup> | `stocks` は箱に入っていない在庫。`unset?` は場所未設定のとき true |
| `BoxGroup` | `key` String, `name` String, `subtotal_label` String, `stocks` Array<StockEntry> | 箱名の順（同名は id 順） |
| `StockEntry` | `stock_id` Integer/nil, `quantity_label` String, `expires_on` Date/nil, `expiry_badge` StockStatus::Badge/nil | 並びは `by_expiry` と同じ（期限昇順、nil は最後、id 順） |

- **ルール**:
  - 在庫の場所は `LocationLabel.location_of(stock)` で決める。場所が nil で箱も nil なら「場所未設定」のまとまりに入れる。名前は `LocationLabel::UNSET`、アイコンは `LocationLabel::DEFAULT_ICON`。
  - 場所未設定のまとまりには箱のまとまりが無い。箱があれば箱の所属場所が決まるため。
  - 小計は、まとまりの中の全在庫（箱の中も含む）の数量の合計を、`QuantityLabel.call(sum, unit, fractions: true)` で表す。
  - キーは `id || object_id`（未保存のモデルでも一意になる）。
- **表示順**:
  - 場所: `[name, id]` の順で、場所未設定は最後。
  - 箱: `[name, id]` の順。
  - 在庫: `[expires_on ? 0 : 1, expires_on, id]` の順。

### ItemDetailPresenter（変更）
- `breakdown_groups` を追加する（`ItemBreakdown.new(item.stocks, unit: item.unit, today:).groups`、メモ化）。
- `breakdown_rows` と `BreakdownRow` は削除する（使われなくなるため）。

### LocationLabel（変更）
- `location_of(stock)` を公開する（`private_class_method` を外す）。

### Views（partial API）

| ファイル | locals | 内容 |
|---|---|---|
| `items/_breakdown.html.erb` | `rows:`, `row_partial:` | 変更なし（コメントだけ更新） |
| `items/_breakdown_location.html.erb` | `row:`（LocationGroup） | `li > section[aria-labelledby]`、h3（icon + 名前）、「小計」+ 値、箱なしの在庫の `ul`、箱ごとの `_breakdown_box` |
| `items/_breakdown_box.html.erb` | `box:`（BoxGroup） | `section[aria-labelledby]`、h4（inventory_2 アイコン + 箱名）、「小計」、在庫の `ul` |
| `items/_breakdown_stock.html.erb` | `stock:`（StockEntry） | `li`: 数量、期限バッジ（`shared/_status_badge`）または「期限なし」 |

- testid:
  - `item-breakdown-location`（`data-location-key`）
  - `item-breakdown-box`（`data-box-key`）
  - `item-breakdown-stock`
  - `item-breakdown-subtotal`
  - `item-breakdown-expiry` / `item-breakdown-no-expiry`
- 見出しの id: `item-breakdown-location-<key>-heading` / `item-breakdown-box-<key>-heading`

## Error Handling
| ケース | 挙動 |
|---|---|
| 在庫なし | `groups` は空。`_breakdown` が空状態を表示する |
| 単位 nil | 数量だけ（例: 「3」） |
| 小計に端数 | 分数表記（例: 1/4 + 1 → 「1 1/4本」） |
| 場所名の重複 | 起きない（一意制約）。起きても id で安定して並ぶ |

## Non-Functional Requirements
- **性能**:
  - まとめはメモリ上で O(n log n) の並び替えで行い、追加のクエリは出さない。
  - request テストで、場所・箱・在庫を増やしてもクエリ数が変わらないことを確認する。
- **アクセシビリティ**:
  - 見出しの階層は h1 → h2 → h3 → h4 で、セクションは `aria-labelledby` でラベル付けする。
  - リストは `ul` / `li` で表す。アイコンは `aria-hidden` にする。
  - 期限は文言付きのバッジで示す。期限なしは文字で示す。
- **セキュリティ**: 場所名・箱名は ERB の自動エスケープで出力する（テストで確認する）。
- **デザイン**: `bg-surface-container-lowest rounded-2xl` のカード、トークンの配色だけを使う（静的スキャン）。

## Testing Strategy
- **Unit `test/presenters/item_breakdown_test.rb`**（未保存のモデルとフィクスチャ）:
  - 在庫なし、在庫 1 件
  - 複数の場所（名前の順）
  - 複数の箱（名前の順）
  - 箱の有無の混在（箱なしが場所の直下）
  - 場所未設定が最後
  - 場所が nil で箱あり → 箱の所属場所
  - 小計（端数、単位なし）
  - 在庫の並び（期限、nil は最後、id）
  - アイコンの既定値
  - キーの一意性
- **Unit `item_detail_presenter_test`**: `breakdown_groups` に委譲すること、クエリが 0 であること。
- **Unit `location_label_test`**: `location_of` が公開されていること。
- **Request `items_controller_test`**:
  - 場所 → 箱の構造、見出しの階層と `aria-labelledby`、小計
  - 期限バッジ・期限なし、空状態、エスケープ
  - 場所・箱を増やしてもクエリ数が一定であること
- **Static**: items のトークンスキャン（新しい partial を含める）
