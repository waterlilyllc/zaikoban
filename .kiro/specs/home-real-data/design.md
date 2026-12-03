# Technical Design — home-real-data

## Overview

ホームのデータソース契約（TICKET-003）を DB から満たす `HomeDashboard::DatabaseSource` を追加し、`HomeController` の既定のソースにする。サマリーの件数とカードの抽出は、備蓄一覧の絞り込み `StockFilter`（TICKET-019）を起点にする。これにより、ホームの件数と「すべて見る」で開く絞り込み一覧の件数が、定義上一致する。`HomeDashboard::DemoSource` は削除する。

**Purpose**: ホームを利用者の実際の備蓄状況の入口にする。
**Users**: 在庫番の利用者（モバイル優先）。
**Impact**:
- `app/presenters/home_dashboard/database_source.rb` を新規に追加し、`demo_source.rb` を削除する。
- `HomeController#index` を 1 行変更する。
- view・値オブジェクト・`HomeDashboard` 本体は変更しない。
- デモデータを前提にしたテストを書き換える。

### Goals
- 件数とカードを `StockFilter` の結果から導き、絞り込み一覧と食い違わないようにする。
- データ量に依らない一定のクエリ数で描画する。
- 空の DB でも空状態で描画する。

### Non-Goals
- view・デザインの変更、セクションの追加。
- 在庫行の無い品目を一覧・ホームで表す仕組み（`StockFilter` の対象外。research.md の論点 A）。
- キャッシュ。

## Architecture

### Architecture Pattern & Boundary Map

```mermaid
flowchart LR
  HC[HomeController#index] --> HD[HomeDashboard]
  HC --> DS[HomeDashboard::DatabaseSource today:]
  HD -- "契約: summary / expiring_stocks / restock_items / unstored_stocks" --> DS
  DS --> SF[StockFilter expiring / restock / unstored]
  SF --> ST[(Stock)]
  DS --> IT[(Item)]
  DS --> SL[ShoppingListItem.unpurchased_item_ids]
  DS --> VO[Summary / ExpiringStock / RestockItem / UnstoredStock]
  SC[StocksController#index ?filter=] --> SF
```

- **一致の保証**: ホームのサマリーと備蓄一覧は同じ `StockFilter.new(key, today:).call(...)` を使う。一覧は 1 在庫行 = 1 カードなので、件数は `call(Stock.all).count` で求める。
- **境界**:
  - `DatabaseSource` は ActiveRecord を使ってよい唯一の層で、値オブジェクトへ変換して返す。
  - view と `HomeDashboard` は ActiveRecord に依存しない（従来どおり）。
- **日付**: `today` を受け取り、`StockFilter`（expiring）と `ExpiryLabel.days_until` に渡す。

### Technology Stack & Alignment

| 層 | 選択 | 備考 |
|---|---|---|
| データソース | `HomeDashboard::DatabaseSource` | PORO。DemoSource と同じ場所 |
| 絞り込み | `StockFilter#call` | 既存。private には触れない |
| 集計 | `GROUP BY items.id` + `COALESCE(SUM(stocks.quantity), 0)` | `StockFilter` の restock と同じ式 |
| 買い物の判定 | `ShoppingListItem.unpurchased_item_ids` | TICKET-017 |
| 場所の表示 | `LocationLabel.name` | 一覧・詳細と同じ規則（場所 / 箱、箱の所属場所で補う） |

## System Flows

```mermaid
sequenceDiagram
  participant C as HomeController
  participant S as DatabaseSource
  participant DB as DB
  C->>S: new(today: Date.current)
  C->>C: HomeDashboard.new(source:)
  Note over C: view が各メソッドを 1 回ずつ呼ぶ
  S->>DB: 在庫ありの品目数（1）
  S->>DB: expiring / restock / unstored の件数（3）
  S->>DB: 期限カード 2 件 + item / location / box(.location) の事前読み込み
  S->>DB: 補充カード 2 品目（集計 1）+ 未購入の判定（1）
  S->>DB: しまい待ち 1 件 + item の事前読み込み
```

## Requirements Traceability

| 要件 | 実現 | 検証 |
|---|---|---|
| 1.1, 1.2 | `HomeController` が `DatabaseSource` を使う。`DemoSource` は削除 | request（フィクスチャの品名が表示される）、DemoSource が存在しないこと |
| 1.3 | 契約の 4 メソッド・値オブジェクトの型 | unit |
| 2.1 | `in_stock_count`: 在庫合計 > 0 の品目数 | unit |
| 2.2–2.4 | `StockFilter(key).call(Stock.all).count` | unit + request（seed で一覧の件数と一致） |
| 2.5 | 件数は limit をかけない別クエリ | unit（カードの上限を超えるデータ） |
| 3.1–3.3 | `expiring_stocks`（`by_expiry`、limit 2、id = item_id） | unit + request（/items/:id へのリンク） |
| 4.1–4.4 | `restock_items`（絞り込みの item_id → 集計・並べ替え、limit 2、`in_shopping_list`） | unit + request |
| 5.1–5.3 | `unstored_stocks`（`created_at desc`、limit 1） | unit + request |
| 6.1 | 空の配列と 0 件 | request（全件削除） |
| 6.2 | 件数に依らないクエリ | request（データ追加前後のクエリ数を比較） |
| 6.3 | `initialize(today:)` | unit（基準日を固定） |

## Components and Interfaces

### HomeDashboard::DatabaseSource

```ruby
class HomeDashboard::DatabaseSource
  EXPIRING_LIMIT = 2
  RESTOCK_LIMIT  = 2
  UNSTORED_LIMIT = 1

  # @param today [Date] 期限の基準日（StockFilter expiring と days_left に使う）
  def initialize(today: Date.current); end

  # @return [HomeDashboard::Summary] 4 件数（いずれも Integer >= 0）
  def summary; end
  # @return [Array<HomeDashboard::ExpiringStock>] 最大 EXPIRING_LIMIT 件。期限の近い順（Stock.by_expiry）
  def expiring_stocks; end
  # @return [Array<HomeDashboard::RestockItem>] 最大 RESTOCK_LIMIT 品目。在庫合計の少ない順 → 品名 → id
  def restock_items; end
  # @return [Array<HomeDashboard::UnstoredStock>] 最大 UNSTORED_LIMIT 件。登録の新しい順
  def unstored_stocks; end
end
```

**件数の定義**

| 件数 | 定義 | 備蓄一覧との対応 |
|---|---|---|
| in_stock_count | 在庫合計（SUM quantity）> 0 の品目数 | 「在庫リストへ」は全件表示（件数は品目単位であることを明記） |
| expiring_count | `StockFilter("expiring").call(Stock.all).count` | `/stocks?filter=expiring` の件数と一致 |
| restock_count | `StockFilter("restock").call(Stock.all).count` | `/stocks?filter=restock` の件数と一致 |
| unstored_count | `StockFilter("unstored").call(Stock.all).count` | `/stocks?filter=unstored` の件数と一致 |

**値オブジェクトへの変換**

- `ExpiringStock`:
  - `id`: stock.item_id
  - `name`: item.name
  - `quantity`: stock.quantity
  - `unit`: item.unit
  - `location_name`: `LocationLabel.name(stock)`。未設定なら nil を渡し、値オブジェクト側の「場所未設定」に任せる。
  - `expires_on`、`days_left`: `ExpiryLabel.days_until(expires_on, today:)`
- `RestockItem`:
  - `id`、`name`、`unit`: 品目の値
  - `quantity`: 在庫合計（BigDecimal）
  - `threshold`: `low_stock_threshold || 0`
  - `in_shopping_list`: `unpurchased_item_ids` に含まれるか
- `UnstoredStock`: `id`（item_id）、`name`、`quantity`、`unit`。

### HomeController（変更）
- `@dashboard = HomeDashboard.new(source: HomeDashboard::DatabaseSource.new(today: Date.current))`

### 削除
- `app/presenters/home_dashboard/demo_source.rb` と `test/presenters/home_dashboard/demo_source_test.rb`。
- `home_demo_data_test.rb` は `home_real_data_test.rb` に置き換える。表示の検証（ラベル・バッジ・エスケープ・アイコン）は引き継ぐ。

## Error Handling
- 空の DB: 件数は 0 で、カードは空配列になる。view は既存の空状態（「該当するものはありません」）を表示する。
- 品目の単位が nil: `QuantityFormat` が単位なしで表示する（既存の挙動）。
- 補充目安が nil で合計 0 の品目: `threshold` は 0 で、バッジは「在庫なし」（`StockStatus` 既存の規則）。

## Testing Strategy

1. **unit**（`test/presenters/home_dashboard/database_source_test.rb`）
   - 基準日を固定し、フィクスチャに作ったデータで次を検証する。
     - 各件数（上限を超えるデータで、件数が limit の影響を受けないこと）。
     - 並び順・上限・値の変換（場所 / 箱の名前、期限切れを含むこと、id = item_id）。
     - 補充の在庫合計と目安、`in_shopping_list`。
   - 空の DB での戻り値。
2. **request**（`test/controllers/home_real_data_test.rb`）
   - seed（`DemoSeed`）のデータで、ホームの 3 件数が `/stocks?filter=…` のカード数と一致すること。
   - カードが `/items/:id` へ遷移すること。
   - 空の DB で空状態になること。
   - データ追加の前後でクエリ数が一定であること。
   - ラベル・バッジ・エスケープ・アイコン。
3. **既存テストの更新**
   - `home_navigation_test`: デモの「/stocks へ遷移」を実データの「/items/:id へ遷移」に変え、スタブ先を `DatabaseSource` にする。
   - `home_shopping_test`、`home_dashboard_test`: スタブ先・ソースを置き換える。
   - `restock_item_shopping_test`: DemoSource のケースを削除する。

## Performance & Scalability
- クエリ数は一定で、目安は 10〜12（件数 4、期限カードと事前読み込み 4〜5、補充 2、しまい待ち 2）。
- 件数は `COUNT` のみで、集計は在庫を持つ品目に限る。インデックスは既存（stocks.item_id / expires_on、shopping_list_items の部分インデックス）で足りる。

## Security Considerations
- 入力なし（GET / のみ）。品名は view でエスケープされる（既存のテストを引き継ぐ）。
