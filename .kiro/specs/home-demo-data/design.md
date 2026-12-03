# Technical Design — home-demo-data

## Overview

本設計は、在庫番（Zaikoban）のホーム画面に固定のデモデータ（サマリー 4 件数、期限カード 2 件、補充カード 2 件、しまい待ちカード 1 件）を表示するための技術設計を定義する。データは DB を使わずインメモリで生成する。表示データの供給元（データソース）は差し替え可能な境界とし、後続チケットで Item / Stock モデルを使う実装に置き換えられるようにする。

**Purpose**: デモ閲覧者が、実データ無しでもアプリの価値（期限・補充・しまい待ちの見える化）を画面から理解できるようにする。
**Users**: デモ閲覧者・ステークホルダー（直接）、後続チケットの開発者（データソース差し替え）。
**Impact**: `app/presenters/` を新設し、`HomeController#index` で presenter を組み立てる。ホームの view に 3 セクション（partial）を追加し、サマリーを 4 件数に拡張する。

### Goals
- view が依存するのは presenter と不変の値オブジェクトだけにする（ActiveRecord に依存しない）
- データソースのインターフェース（4 メソッド）を定め、デモ実装を提供する
- 日数ラベル・警告判定・数量整形を値オブジェクトに閉じ込め、単体テストで検証する
- ホーム表示時に DB クエリが 0 件であることをテストで保証する
- 既存のトークン直書き検出テストに通る UI にする

### Non-Goals
- 実モデルを使うデータソース（`RecordSource`）の実装（seeds の TICKET-022 マージ後の別チケット）
- カード・サマリーからの画面遷移（TICKET-004）
- 本格的な空状態 UI（TICKET-018）、「使った」などのアクション（TICKET-010）
- `db/seeds.rb`、`config/routes.rb`、`app/views/stocks/*`、レイアウトの `<title>`、`app/models`、`db/` の変更

## Architecture

### Existing Architecture Analysis
- `HomeController#index` は空で、view は静的 partial（header / summary / actions / bottom_nav）を描画している。
- 配色・アイコンは TICKET-002 のトークン（`DesignTokens`）と `icon` ヘルパを使う。`test/views/home_token_usage_test.rb` が `app/views/home/**/*.erb` の直書き（既定パレット・任意値の色・素のアイコン）を禁止している。
- ドメインモデル（TICKET-021）: `Item(name, category, unit, low_stock_threshold)`、`Stock(item, location?, box?, quantity, expires_on?)`。`Stock.expiring_within` / `Stock.by_expiry`、`Item#low_stock?` / `#total_quantity` がある。しまい待ちは `Stock.where(location_id: nil)` に相当する。

### Architecture Pattern & Boundary Map

採択パターン: **Presenter + Strategy（データソース）+ Value Object**

```mermaid
graph TB
    Ctl[HomeController index]
    Dash[HomeDashboard presenter]
    Demo[HomeDashboard DemoSource]
    Future[Future RecordSource]
    VO[Value Objects Summary ExpiringStock RestockItem UnstoredStock]
    Views[home index and partials]
    Models[Item Stock models]

    Ctl -->|new source DemoSource| Dash
    Dash -->|source interface| Demo
    Dash -.->|same interface| Future
    Future -.-> Models
    Demo -->|builds| VO
    Dash -->|exposes| VO
    Ctl -->|at dashboard| Views
    Views -->|reads| VO
```

**Architecture Integration**:
- Selected pattern: データソースを Strategy として注入する。presenter は並び替えなどの表示向けの整形だけを受け持つ。
- Domain/feature boundaries: `app/presenters/home_dashboard*`（表示データ）、`app/views/home/*`（描画）、`HomeController`（組み立て）。`app/models` は参照もしない。
- Existing patterns preserved: partial 構成と `data-testid`、`icon` ヘルパ、トークンクラス。
- New components rationale: 差し替え境界（Req 1）、DB 非依存（Req 2.5）、ロジックのテスト容易性（Req 10）。
- Steering compliance: structure.md の「複雑なロジックは分離」、tech.md のトークン運用に従う。gem の追加はない。

### Technology Stack

| Layer | Choice / Version | Role in Feature | Notes |
|-------|------------------|-----------------|-------|
| Presenter / VO | Plain Ruby（Ruby 3.2 `Data.define`） | 表示データとその供給境界 | `app/presenters/` は autoload される |
| Controller | Rails 7.1 ActionController | presenter の組み立て | 既存 |
| View | ERB partial + `icon` ヘルパ + Tailwind トークン | カード描画 | 既存の仕組み |
| Testing | Minitest（`ActiveSupport::TestCase`、`ActionDispatch::IntegrationTest`） | 単体・request・クエリ数 | gem 追加なし |

## System Flows

```mermaid
sequenceDiagram
    participant B as Browser
    participant C as HomeController
    participant D as HomeDashboard
    participant S as DemoSource
    participant V as home views

    B->>C: GET /
    C->>S: new(today: Date.current)
    C->>D: new(source: S)
    C->>V: render index (@dashboard)
    V->>D: summary / expiring_stocks / restock_items / unstored_stocks
    D->>S: same methods
    S-->>D: frozen value objects
    D-->>V: value objects (expiring sorted by expires_on)
    V-->>B: 200 HTML (no SQL)
```

## Requirements Traceability

| Req | Summary | Components | Interfaces | Flows |
|-----|---------|------------|------------|-------|
| 1.1, 1.2 | データソース境界 | HomeDashboard, Source interface | `summary` / `expiring_stocks` / `restock_items` / `unstored_stocks` | System Flow |
| 1.3 | 値オブジェクトを渡す | Value Objects | `Data.define` | — |
| 1.4 | デモソースの使用 | HomeController | `HomeDashboard.new(source: DemoSource.new)` | System Flow |
| 1.5 | gem 不要 | 全体 | — | — |
| 2.1–2.6 | 固定デモデータ | DemoSource | `new(today:)` | — |
| 3.1–3.4 | サマリー 4 件数 | Summary, `_summary` | `Summary#*_count` | — |
| 4.1 | 期限順 | HomeDashboard | `expiring_stocks` | — |
| 4.2, 4.3 | 期限カードの内容・ラベル | ExpiringStock, `_expiring` | `days_left_label`, `quantity_label`, `location_label` | — |
| 4.4, 4.5 | 色分け | ExpiringStock, `_expiring` | `urgent?` | — |
| 5.1, 5.2 | 補充カード | RestockItem, `_restock` | `quantity_label`, `threshold_label` | — |
| 6.1, 6.2 | しまい待ちカード | UnstoredStock, `_unstored` | `quantity_label` | — |
| 7.1 | 空一覧 | `_section` | `items.empty?` | — |
| 7.2 | 場所未設定 | ExpiringStock | `location_label` | — |
| 7.3 | エスケープ | ERB `<%= %>` | — | — |
| 8.1–8.6 | トークン・a11y・testid | partials | class / `data-testid` / `ul`・`li` | — |
| 9.1–9.5 | スコープ境界 | — | — | — |
| 10.1–10.5 | テスト | 各テスト | — | Testing Strategy |

## Components and Interfaces

### 概要

| Component | Domain/Layer | Intent | Req Coverage | Key Dependencies | Contracts |
|-----------|--------------|--------|--------------|------------------|-----------|
| HomeDashboard | Presenter | view 向けにデータソースを包み、整形する | 1.1–1.3, 4.1 | Source (P0) | Service |
| Source interface | Contract | データソースが満たすべき形 | 1.2 | — | Service |
| HomeDashboard::DemoSource | Data Source | 固定デモデータ | 1.4, 2.1–2.6, 3.3 | Value Objects (P0) | Service |
| HomeDashboard::Summary | Value Object | 4 件数 | 3.1–3.3 | — | State |
| HomeDashboard::ExpiringStock | Value Object | 期限カード 1 件 | 4.2–4.5, 7.2 | QuantityFormat (P0) | State |
| HomeDashboard::RestockItem | Value Object | 補充カード 1 件 | 5.2 | QuantityFormat (P0) | State |
| HomeDashboard::UnstoredStock | Value Object | しまい待ちカード 1 件 | 6.2 | QuantityFormat (P0) | State |
| HomeDashboard::QuantityFormat | Utility | 数量＋単位の整形 | 2.2, 4.2, 5.2, 6.2 | — | Service |
| HomeController | Controller | presenter の組み立て | 1.4 | HomeDashboard (P0) | Service |
| home partials | View | サマリー・3 セクションの描画 | 3.x, 4.x, 5.x, 6.x, 7.x, 8.x | icon helper (P0) | — |

### Presenter Layer

#### HomeDashboard

| Field | Detail |
|-------|--------|
| Intent | データソースを受け取り、view が使う 4 種類のデータを返す |
| Requirements | 1.1, 1.2, 1.3, 4.1 |

**Responsibilities & Constraints**
- 状態を持たず、`source` への委譲と表示向けの整形（期限順の並び替え）だけを行う
- `expiring_stocks` は `expires_on` の昇順に並べる（同日の場合は name 順）
- 戻り値の配列は frozen にする

##### Service Interface
```ruby
class HomeDashboard
  # @param source [#summary, #expiring_stocks, #restock_items, #unstored_stocks]
  def initialize(source:); end

  # @return [HomeDashboard::Summary]
  def summary; end

  # @return [Array<HomeDashboard::ExpiringStock>] 期限の近い順（frozen）
  def expiring_stocks; end

  # @return [Array<HomeDashboard::RestockItem>]（frozen）
  def restock_items; end

  # @return [Array<HomeDashboard::UnstoredStock>]（frozen）
  def unstored_stocks; end
end
```

#### Source interface（データソース契約）

データソースは次の 4 つの公開メソッドを持つ任意のオブジェクトとする（duck typing）。

| Method | Return | 制約 |
|--------|--------|------|
| `summary` | `HomeDashboard::Summary` | 件数は 0 以上の Integer |
| `expiring_stocks` | `Array<HomeDashboard::ExpiringStock>` | 並び順は問わない（presenter が並べる） |
| `restock_items` | `Array<HomeDashboard::RestockItem>` | — |
| `unstored_stocks` | `Array<HomeDashboard::UnstoredStock>` | — |

将来の `RecordSource` の対応付け（参考。本チケットでは実装しない）:
- `expiring_stocks` ← `Stock.includes(:item, :location).expiring_within(N).by_expiry.limit(K)`
- `restock_items` ← `Item.includes(:stocks)` を `low_stock?` で絞り込む
- `unstored_stocks` ← `Stock.includes(:item).where(location_id: nil)`
- `summary` ← カードの件数ではなく、各条件の総件数を別に数える（`count`）。在庫ありは在庫数量が 0 より大きい Item の数

#### HomeDashboard::DemoSource

| Field | Detail |
|-------|--------|
| Intent | DB を使わずに固定のデモデータを返す |
| Requirements | 1.4, 2.1–2.6, 3.3 |

```ruby
class HomeDashboard::DemoSource
  IN_STOCK_COUNT = 24
  # @param today [Date] 期限日の基準日（既定: Date.current）
  def initialize(today: Date.current); end
  def summary; end          # Summary(in_stock: 24, expiring: 2, restock: 2, unstored: 1)
  def expiring_stocks; end  # 2 件
  def restock_items; end    # 2 件
  def unstored_stocks; end  # 1 件
end
```

**固定データ（確定値）**

| 種別 | 品名 | 数量 | 単位 | その他 |
|------|------|------|------|--------|
| 期限 | 牛乳 | 1 | 本 | 冷蔵庫、基準日 + 2 日 |
| 期限 | レトルトカレー | 3 | 個 | キッチン棚、基準日 + 12 日 |
| 補充 | トイレットペーパー | 2 | ロール | 目安 6 |
| 補充 | ミネラルウォーター 2L | 1 | 本 | 目安 6 |
| しまい待ち | ティッシュペーパー | 5 | 箱 | 場所未設定 |

サマリー: 在庫あり 24 / 期限間近 2 / 要補充 2 / しまい待ち 1（期限間近・要補充・しまい待ちの件数は各配列の件数から算出する）。

### Value Objects（`Data.define`、全てキーワード引数必須・不変）

| Class | Members | Methods |
|-------|---------|---------|
| `Summary` | `in_stock_count`, `expiring_count`, `restock_count`, `unstored_count`（Integer） | — |
| `ExpiringStock` | `name`(String), `quantity`(Numeric), `unit`(String?), `location_name`(String?), `expires_on`(Date), `days_left`(Integer) | `quantity_label`, `location_label`, `days_left_label`, `urgent?` |
| `RestockItem` | `name`, `quantity`, `threshold`(Numeric), `unit` | `quantity_label`, `threshold_label` |
| `UnstoredStock` | `name`, `quantity`, `unit` | `quantity_label` |

- `days_left_label`: `days_left < 0` → 「期限切れ」、`== 0` → 「今日まで」、それ以外 → 「残り#{days_left}日」
- `urgent?`: `days_left <= 3`（`URGENT_DAYS = 3`、期限切れも含む）
- `location_label`: `location_name.presence || "場所未設定"`
- `HomeDashboard::QuantityFormat.call(quantity, unit)`: 整数値なら小数点以下を省く（`2.0` → `"2"`、`1.5` → `"1.5"`）。`unit` が nil のときは数値のみ

### Controller

#### HomeController
```ruby
class HomeController < ApplicationController
  def index
    @dashboard = HomeDashboard.new(source: HomeDashboard::DemoSource.new)
  end
end
```
- 差し替えの位置はこの 1 行だけにする。

### View Layer

| Partial | testid | 内容 |
|---------|--------|------|
| `_summary` | `home-summary`（既存）/ 各タイル `summary-in-stock` 等 | `<dl>` の 2x2 グリッド。在庫あり（`bg-primary-fixed` / `text-primary`）、期限間近（`bg-error-container` / `text-on-error-container`）、要補充（`bg-secondary-container` / `text-secondary`）、しまい待ち（`bg-tertiary-fixed` / `text-on-tertiary-fixed`） |
| `_section`（レイアウト partial） | 呼び出し側から指定 | `<section>` + `h2`（`font-headline`）+ 空のときは「該当するものはありません」、あれば `<ul>` で yield |
| `_expiring` | `home-expiring` / 各カード `expiring-card` | 品名（h3）、場所（`location_on` アイコン）、数量、残り日数バッジ（urgent: `bg-error-container text-on-error-container`、通常: `bg-tertiary-fixed text-on-tertiary-fixed`） |
| `_restock` | `home-restock` / `restock-card` | 品名、「残り 2ロール / 目安 6ロール」、`inventory` アイコン |
| `_unstored` | `home-unstored` / `unstored-card` | 品名、数量、「場所未設定」（`move_to_inbox` アイコン） |

- カードは `<li><article class="flex items-center gap-3 rounded-xl border border-outline-variant bg-surface-container-lowest p-4">` とする（`stock-list-fixed.html` のカードを、任意値を使わない形に寄せる）。
- 並び: header → summary → actions → expiring → restock → unstored → bottom_nav（主要アクションを上に置く方針を維持）。
- partial には locals で値を渡し、partial の中ではインスタンス変数を参照しない。
- リンク（`<a>`）は置かない（TICKET-004）。

## Data Models
永続データはない。値オブジェクトの定義は上記のとおり。

## Error Handling

| 事象 | 応答 |
|------|------|
| セクションが 0 件 | 「該当するものはありません」を表示（Req 7.1） |
| `location_name` が nil / 空 | 「場所未設定」（Req 7.2） |
| `unit` が nil | 数値のみ表示 |
| 品名に HTML 特殊文字 | ERB の自動エスケープで出力（Req 7.3） |
| 値オブジェクトのキーワード不足 | `ArgumentError`（`Data.define` 標準、開発時に検知） |
| データソースがインターフェースを満たさない | `NoMethodError`（開発時に検知。request テストで担保） |

## Testing Strategy

- **Unit: Value Objects（`test/presenters/home_dashboard/*_test.rb`）**
  - `days_left_label` の 3 分岐、`urgent?` の境界（3 / 4 日、負の値）
  - `location_label` のフォールバック、`QuantityFormat` の整数・小数・単位なし
  - 不変性（`Data` は setter を持たない）
- **Unit: DemoSource**: 件数（2 / 2 / 1）、基準日を注入したときの `expires_on` / `days_left`、サマリーと配列件数の一致、DB クエリ 0 件
- **Unit: HomeDashboard**: スタブのデータソースで、期限順の並び替え・委譲・frozen を確認
- **Request（`test/controllers/home_controller_test.rb` 追記）**
  - サマリー 4 件数の表示（24 / 2 / 2 / 1）
  - 各セクションのカード件数（2 / 2 / 1）と主要文言（牛乳・残り2日など）
  - 期限カードのバッジの色分け（牛乳は error、カレーは tertiary）
  - `GET /` で SQL が 0 件（`sql.active_record` を購読し、SCHEMA / TRANSACTION を除外）
  - リンク（`a[href]`）がホーム本体に無いこと
- **Static scan**: 既存の `home_token_usage_test.rb` に新しい partial も含まれる（glob で自動的に対象になる）

## Security Considerations
- 表示値はすべて ERB の自動エスケープを通す。`raw` / `html_safe` は使わない。
- 外部入力は無い（固定データ）。将来のデータソースでも、ユーザー入力の品名がエスケープされる構造は変わらない。

## Accessibility
- セクションは `section` + `h2`、カードは `ul > li > article` + `h3` で見出し階層を保つ。
- サマリーは `dl / dt / dd` でラベルと数値を対応付ける。
- 残り日数は色に加えてテキストでも示す（Req 8.5）。アイコンは `icon` ヘルパで `aria-hidden` にする。
- コントラスト: `on-error-container`(#93000a) / `error-container`(#ffdad6) ≈ 7.2:1、`on-tertiary-fixed`(#2d1600) / `tertiary-fixed`(#ffdcbf) ≈ 13.2:1、`secondary` / `secondary-container` ≈ 4.9:1、`on-surface-variant` / `surface-container-lowest` ≈ 9.3:1。いずれも AA を満たす。

## Performance & Scalability
- DB クエリ 0 件。値オブジェクトは 1 リクエストあたり数個。
- 将来の `RecordSource` では `includes` と `limit` で N+1 と過剰な取得を避ける（上記の対応付けを参照）。
