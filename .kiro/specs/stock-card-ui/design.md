# Technical Design — stock-card-ui

## Overview

**Purpose**: 備蓄一覧のカードに、実モデル由来の名前・場所・数量・期限を表示する。カード全体をタップ可能にし、ダミーデータで複数枚を表示する。
**Users**: 家庭の備蓄を管理するエンドユーザー（スマホ主用）。
**Impact**:
- `app/presenters/` を新設し、`StockCardPresenter` と `DummyStocks` を置く。
- `StocksController#index` がダミーデータを presenter で包んで渡すようにする。
- `stocks/_stock_card` のインターフェースを拡張する（`location_icon` / `expiry_tone` / `url`）。
- モデル・DB・layout・home・seed は変更しない。

### Goals
- 表示ロジックを presenter に集約し、境界値を単体テストで保証する。
- `/stocks` でダミーのカードを複数表示する（Issue #12 の完了条件）。
- FIX の見た目とトークン規約を維持する。

### Non-Goals
- DB からの在庫取得、並び順、ページング（TICKET-007 / 022 以降）
- 詳細画面とその URL（TICKET-008）
- 「使った」の非同期処理（後続）
- 写真表示（モデルに画像カラムが無い）
- 検索・カテゴリ絞り込み（TICKET-007）

## Architecture

```mermaid
graph TB
    Ctl[StocksController index]
    Dummy[DummyStocks build today]
    Pres[StockCardPresenter]
    Index[stocks index]
    Card[stocks _stock_card]
    Models[Stock Item Location Box 未保存]

    Ctl --> Dummy
    Dummy --> Models
    Ctl -->|map| Pres
    Pres -->|wraps| Models
    Ctl -->|@stocks presenters| Index
    Index -->|collection| Card
    Card -->|duck typing| Pres
```

- Pattern: Presenter（PORO）+ partial のダックタイピング。カード partial はモデルを直接参照しない。
- 依存方向: Controller → DummyStocks / Presenter → Models。partial は Presenter のインターフェースだけを知る。
- Steering:
  - structure.md: Fat Model / Skinny Controller、画面単位の view 分割
  - tech.md: トークン規約、`icon` ヘルパ

### Technology Stack

| Layer | Choice | Role |
|-------|--------|------|
| Presenter | Ruby PORO（`app/presenters`、Zeitwerk で autoload） | 表示値の算出 |
| Model | 既存の Stock / Item / Location / Box | 入力（未保存インスタンス） |
| View | ERB partial、`DesignTokensHelper#icon` | 描画 |
| Test | Minitest（`ActiveSupport::TestCase`、`ActionView::TestCase`、`ActionDispatch::IntegrationTest`） | 単体 / view / 統合 |

## System Flows

```mermaid
sequenceDiagram
    participant B as Browser
    participant C as StocksController
    participant D as DummyStocks
    participant P as StockCardPresenter
    participant V as stocks index
    B->>C: GET /stocks
    C->>D: build(today: Date.current)
    D-->>C: Array of unsaved Stock
    C->>P: new(stock, today:) for each
    C->>V: render @stocks
    V->>V: render stock_card collection
```

## Requirements Traceability

| Req | Components | Interface |
|-----|------------|-----------|
| 1.1–1.4 | StockCardPresenter | 公開メソッド一覧（下記） |
| 2.1–2.5 | StockCardPresenter#location_name / #location_icon | |
| 3.1–3.6 | StockCardPresenter#remaining_label | |
| 4.1–4.5 | StockCardPresenter#expiry_label / #expiry_tone | |
| 4.6 | stocks/_stock_card | `EXPIRY_TONE_CLASSES` |
| 5.1–5.4 | stocks/_stock_card、StockCardPresenter#url | 全面リンク、`focus-visible:ring` |
| 6.1–6.4 | StocksController、DummyStocks | `DummyStocks.build(today:)` |
| 7.1–7.4 | 全体 | トークン検査、ERB エスケープ、単体テスト |

## Components and Interfaces

### StockCardPresenter（`app/presenters/stock_card_presenter.rb`）

```ruby
class StockCardPresenter
  DEFAULT_LOCATION_ICON = "location_on"
  NO_LOCATION_LABEL = HomeDashboard::UNSET_LOCATION_LABEL # "場所未設定"（ホームと共通）
  LOCATION_SEPARATOR = " / "
  # 数量・期限の規則は共通フォーマッタ（QuantityLabel / ExpiryLabel、下記）に委譲する
  DETAIL_URL_PLACEHOLDER = "#" # TICKET-008 で詳細パスへ

  def initialize(stock, today: Date.current)
  def name            -> String                  # stock.item.name
  def location_name   -> String                  # "冷蔵庫" | "納戸 / 防災ボックス" | "場所未設定"
  def location_icon   -> String                  # location.icon.presence || "location_on"
  def image_url       -> nil                     # 画像カラムが無いため常に nil
  def remaining_label -> String                  # "3" | "1/4" | "1 1/2" | "1.2" | "0" + unit
  def expiry_label    -> String | nil            # "期限切れ" | "今日まで" | "残りN日" | nil
  def expiry_tone     -> :danger | :warning | :normal | nil
  def url             -> String                  # "#"
end
```

- Preconditions: `stock.item` が存在する（Stock の `belongs_to :item` が必須であることと同じ前提）。
- Invariants:
  - DB へのクエリを発行しない。関連は渡されたオブジェクトのものだけを使う。
  - 同じ入力と基準日に対して同じ出力を返す。
- 場所の解決: `stock.location || stock.box&.location`。箱名は `stock.box&.name`。
- 数量の書式:
  1. `q = stock.quantity.to_d`（nil は 0）
  2. `int = q.floor`、`frac = q - int`
  3. `frac == 0` なら `int`
  4. `frac` が `FRACTIONS` にあれば、`int == 0` で分数のみ、それ以外は `"#{int} #{分数}"`
  5. それ以外は `q.to_s("F")` から末尾の 0 を除いた小数
  6. 最後に unit を連結する
- 期限:
  - `days = (expires_on - today).to_i`
  - `days < 0` → 期限切れ、`days == 0` → 今日まで、それ以外 → 残り#{days}日
  - tone: `days <= 3` → `:danger`、`days <= 7` → `:warning`、それ以外 → `:normal`

### DummyStocks（`app/presenters/dummy_stocks.rb`）

```ruby
module DummyStocks
  def self.build(today: Date.current) -> Array<Stock>  # 未保存。DB への書き込み・レコード読み取りなし
end
```

| # | 品名 | 単位 | 数量 | 場所 / 箱 | 期限（today 起点） | 想定表示 |
|---|------|------|------|-----------|-------------------|----------|
| 1 | 牛乳 | – | 0.25 | 冷蔵庫（kitchen） | +2 | 1/4 / 残り2日 / danger |
| 2 | 卵 | 個 | 6 | 冷蔵庫 | 0 | 6個 / 今日まで / danger |
| 3 | ヨーグルト | – | 1 | 冷蔵庫 | -1 | 1 / 期限切れ / danger |
| 4 | お米 | kg | 2.5 | キッチン収納（kitchen）/ 米びつ | +5 | 2 1/2kg / 残り5日 / warning |
| 5 | 保存水 | 本 | 12 | 納戸（inventory_2）/ 防災ボックス | +365 | 12本 / 残り365日 / normal |
| 6 | トイレットペーパー | ロール | 8 | 納戸 | nil | 8ロール / 期限なし |
| 7 | 乾電池 | 本 | 0 | 未設定 | nil | 0本 / 場所未設定 |

### StocksController

```ruby
def index
  today = Date.current
  @stocks = DummyStocks.build(today:).map { |stock| StockCardPresenter.new(stock, today:) }
end
```
- TICKET-007 / 022 で `Stock.includes(:item, :location, box: :location).by_expiry` に差し替える予定。presenter はそのまま使える。

### stocks/_stock_card（インターフェース拡張）

| Local / メソッド | 変更 |
|------------------|------|
| `stock.location_icon` | 追加。`kitchen` 固定から差し替え |
| `stock.expiry_tone` | 追加。バッジの配色を選ぶ |
| `stock.url` | 追加（任意）。`local_assigns[:url]` → `stock.url` → `"#"` の順で採用 |

- 期限バッジの配色（トークン）:
  - `danger`: `bg-error-container text-on-error-container`（FIX と同じ）
  - `warning`: `bg-tertiary-fixed text-on-tertiary-fixed`（ホームの期限バッジと同じ）
  - `normal` / 未知の値: `bg-surface-container-high text-on-surface-variant`
- 全面リンクに `focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary` を追加する（Req 5.3）。
- バッジには `data-tone` 属性を付け、テストで検証できるようにする。

### 共通フォーマッタ（TICKET-003 との共有、PR #37 マージ後に抽出）

TICKET-003 のホーム presenter（`HomeDashboard::QuantityFormat` / `HomeDashboard::ExpiringStock`）とカードで同じ規則を重複させないように、`app/presenters/` 直下に抽出した。

```ruby
module QuantityLabel
  FRACTIONS = { 0.25 => "1/4", 0.33 => "1/3", 0.5 => "1/2", 0.67 => "2/3", 0.75 => "3/4" } # BigDecimal キー
  def self.call(quantity, unit, fractions: false) -> String
  # 既定は小数表記（ホーム: 0.25 → "0.25"）。fractions: true で分数表記（カード: 0.25 → "1/4"、1.5 → "1 1/2"）
  # nil は 0、unit が空なら付けない
end

module ExpiryLabel
  URGENT_DAYS = 3   # 期限切れ〜残り3日 → :danger（ホームの urgent? と同じ）
  WARNING_DAYS = 7  # 〜残り7日 → :warning
  def self.days_until(expires_on, today: Date.current) -> Integer | nil
  def self.text(days_left)    -> "期限切れ" | "今日まで" | "残りN日" | nil
  def self.tone(days_left)    -> :danger | :warning | :normal | nil
  def self.urgent?(days_left) -> Boolean
end
```

- `HomeDashboard::QuantityFormat.call` は `QuantityLabel.call(quantity, unit)` に委譲する。
- `HomeDashboard::ExpiringStock#days_left_label` と `#urgent?` は `ExpiryLabel` に委譲する。`URGENT_DAYS` は `ExpiryLabel::URGENT_DAYS` を参照する。
- 公開インターフェースと既存テストはそのまま維持する。
- カードの分数表記は、共通フォーマッタをフォークせず `fractions:` オプションで拡張して実現する。

## Data Models

モデルの変更は無い。入力として使う属性は次のとおり。
- `Stock#quantity`（BigDecimal）、`#expires_on`（Date | nil）、`#item`、`#location`、`#box`
- `Item#name`、`#unit`
- `Location#name`、`#icon`
- `Box#name`、`#location`

## Error Handling

| シナリオ | 対応 |
|----------|------|
| quantity が nil（未保存インスタンスで未設定） | 0 として扱う |
| unit が空文字 | 単位を付けない（`presence`） |
| location も box も無い | 「場所未設定」と既定アイコン |
| box のみ（location が補完前） | `box.location` を使う |
| expiry_tone が想定外 | partial は normal の配色にフォールバック |
| item が nil | 前提違反。`NoMethodError` でテストが検出する（モデルの検証で保存不可） |

## Testing Strategy

- **Unit（`test/presenters/quantity_label_test.rb` / `expiry_label_test.rb`）**: 共通規則の網羅（小数 / 分数 / 帯分数 / 単位 / nil、期限の境界 -1・0・1・3・4・7・8 日と nil、urgent?）
- **Unit（`test/presenters/stock_card_presenter_test.rb`）**:
  - name
  - 場所: 場所のみ / 場所 + 箱 / 箱のみ / 両方なし / アイコンあり・なし
  - 数量: 整数 / 0 / 0.25 / 0.33 / 0.5 / 0.67 / 0.75 / 1.5 / 1.2 / 単位あり / 単位が空文字 / nil
  - 期限: nil / -1 / 0 / 1 / 3 / 4 / 7 / 8 日（ラベルと tone の境界）、today の注入、既定値の `Date.current`（`travel_to` で確認）
  - url / image_url
  - DB クエリが発生しないこと（`assert_no_queries` 相当として `sql.active_record` を購読し、SCHEMA 以外の発行が無いことを確認）
- **Unit（`test/presenters/dummy_stocks_test.rb`）**:
  - 複数件であること、すべて未保存であること
  - 必要なパターン（期限切れ / 今日 / 期限なし / 箱あり / 場所なし / 端数 / 0）を含むこと
  - DB へのクエリ・書き込みが無いこと
- **View（`test/views/stocks_view_test.rb`）**:
  - tone ごとのバッジ配色と `data-tone`
  - `location_icon` の反映
  - `stock.url` の採用、フォーカスリングのクラス
- **Integration（`test/controllers/stocks_controller_test.rb`）**:
  - `/stocks` でカードが複数枚表示されること
  - 期限切れ / 今日まで / 場所未設定などの文言が出ること
  - 空状態が出ないこと
- **Static**: 共有のトークン検査（既存）

## Security Considerations
- 表示文字列（品名・場所名・箱名・単位）は ERB の既定エスケープで出力する。presenter は HTML を組み立てない。
- `location_icon` はリガチャ名としてエスケープ済みのテキストで出力されるため、注入のリスクは無い。

## Performance & Scalability
- presenter は関連オブジェクトを読むだけ。DB 化した後は `includes(:item, :location, box: :location)` で N+1 を防ぐ（TICKET-007 / 022 への申し送り）。
- カードは引き続きコレクションレンダリングで描画する。

## Accessibility
- 全面リンクは `aria-label="<品名>の詳細"` とし、キーボード用のフォーカスリングを付ける。
- 期限バッジは文言で意味を伝え、色だけに頼らない。
- 場所アイコンは装飾扱い（`icon` ヘルパが `aria-hidden` を付与する）。
