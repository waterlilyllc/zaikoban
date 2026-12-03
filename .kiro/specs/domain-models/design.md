# Technical Design — domain-models

## Overview

本設計は、在庫番の中心ドメイン「備蓄アイテム（Item）」「在庫内訳（Stock）」「収納場所（Location）」「箱（Box）」「買い物リスト項目（ShoppingListItem）」を Active Record モデルとして定義する。DB スキーマ（PostgreSQL 15）・関連付け・バリデーション・削除時挙動・最小限のドメインメソッド（集計・スコープ・状態切替）を対象とし、後続の画面系チケットがスキーマ変更なしに着手できる土台を提供する。

**Purpose**: 「何がどこにどれだけあるか」「何を買うべきか」をデータとして表現できる状態にする。
**Users**: 後続チケットの開発者（一覧・詳細・追加フォーム・買い物リスト・seed）。
**Impact**: 空の `db/schema.rb` に 5 テーブルを追加し、`app/models` に 5 モデルを追加する。既存の View / Controller / Route には影響しない。

### Goals
- 5 モデルのテーブル・関連付け・バリデーション・削除時挙動を定義する
- アプリ層バリデーションと DB 制約（NOT NULL / FK / UNIQUE / CHECK）を二重に担保する
- 一覧・詳細・状態表示に必要な集計（合計量・直近期限・在庫少なめ）とスコープを提供する
- 全要件をモデルテスト（Minitest + fixtures）で検証する

### Non-Goals
- 写真（Active Storage 導入・`has_one_attached`）→ TICKET-012
- 使う / 補充 の数量増減ロジック・買い物→補充の連携処理 → TICKET-010 / 017
- 期限ラベル文言・状態の見た目（「残り2日」等）→ TICKET-019
- カテゴリの表示ラベル i18n（`config/locales`）→ 画面系チケット
- seed データ → TICKET-022
- 認証・マルチユーザー（世帯単位の分離）→ MVP 外

## Architecture

### Existing Architecture Analysis
- `app/models` は `ApplicationRecord` のみ。`db/migrate` 未作成、`db/schema.rb` は `version: 0`。
- テストは Minitest（`parallelize` 有効）。`test_helper.rb` に `fixtures :all` が無い。
- `active_storage/engine` は require 済みだがテーブル未作成（TICKET-012 で `active_storage:install`）。

### Architecture Pattern & Boundary Map

Rails 標準の Active Record パターン（Fat Model）。ドメインロジックはモデルに集約し、Service Object は作らない（MVP の規模では不要）。

```mermaid
erDiagram
    ITEM ||--o{ STOCK : "has_many (dependent: destroy)"
    ITEM |o--o{ SHOPPING_LIST_ITEM : "has_many (dependent: nullify)"
    LOCATION ||--o{ BOX : "has_many (restrict_with_error)"
    LOCATION |o--o{ STOCK : "has_many (restrict_with_error)"
    BOX |o--o{ STOCK : "has_many (restrict_with_error)"

    ITEM {
        bigint id PK
        string name "NOT NULL, UNIQUE"
        string category "NOT NULL, default other"
        string unit "NULL"
        text note "NULL"
        decimal low_stock_threshold "NULL, >= 0"
    }
    STOCK {
        bigint id PK
        bigint item_id FK "NOT NULL"
        bigint location_id FK "NULL"
        bigint box_id FK "NULL"
        decimal quantity "NOT NULL, default 0, >= 0"
        date expires_on "NULL"
    }
    LOCATION {
        bigint id PK
        string name "NOT NULL, UNIQUE"
        string icon "NULL"
    }
    BOX {
        bigint id PK
        bigint location_id FK "NOT NULL"
        string name "NOT NULL, UNIQUE(location_id, name)"
    }
    SHOPPING_LIST_ITEM {
        bigint id PK
        bigint item_id FK "NULL"
        string name "NOT NULL"
        decimal quantity "NULL, > 0"
        datetime purchased_at "NULL"
    }
```

**境界**: 本チケットが所有するのは `db/migrate/*`, `db/schema.rb`, `app/models/{item,stock,location,box,shopping_list_item}.rb`, `test/models/*`, `test/fixtures/*`。それ以外（`test/test_helper.rb` 含む）は変更しない。

### Technology Stack

| Layer | Choice / Version | Role | Notes |
|---|---|---|---|
| ORM | Active Record (Rails 7.1.5) | モデル・関連・バリデーション | `normalizes` / `enum validate:` / `t.check_constraint` を使用（いずれも 7.1 で利用可） |
| DB | PostgreSQL 15 | 永続化・制約 | 部分一意インデックス、CHECK 制約、`NULLS LAST` |
| Test | Minitest + fixtures | モデルテスト | 追加 gem なし |

## System Flows

モデル単体の定義が中心のため、状態遷移のみ示す。

```mermaid
stateDiagram-v2
    [*] --> 未購入: create (purchased_at = NULL)
    未購入 --> 購入済み: mark_purchased! (purchased_at = 現在時刻)
    購入済み --> 未購入: mark_unpurchased! (purchased_at = NULL)
```

Stock 保存時の場所補完・整合性チェック:

```mermaid
flowchart TD
    A[before_validation] --> B{box あり かつ location なし?}
    B -- Yes --> C[location = box.location]
    B -- No --> D[validate]
    C --> D
    D --> E{box あり かつ box.location_id != location_id?}
    E -- Yes --> F[errors.add :box, :mismatch_location]
    E -- No --> G[保存]
```

## Requirements Traceability

| Req | 概要 | コンポーネント | 手段 |
|---|---|---|---|
| 1.1 | Item の属性 | Item / items | カラム定義 |
| 1.2 | 名前必須 | Item | `validates :name, presence` + NOT NULL |
| 1.3 | 名前一意 | Item | `uniqueness` + UNIQUE index |
| 1.4 | カテゴリ値制限 | Item | string enum `validate: true` |
| 1.5 | カテゴリ既定値 | Item / items | DB default `"other"` + enum default |
| 1.6 | しきい値 >= 0 | Item / items | numericality + CHECK |
| 1.7 | 名前の空白除去 | Item | `normalizes :name` |
| 2.1 | Stock の属性 | Stock / stocks | カラム定義 |
| 2.2 | Item 1:N Stock | Item | `has_many :stocks` |
| 2.3 | 数量必須・非負 | Stock | numericality + NOT NULL + CHECK |
| 2.4 | 端数数量 | stocks.quantity | `decimal(10,2)` |
| 2.5 | 箱と場所の整合 | Stock | カスタムバリデーション |
| 2.6 | 場所の補完 | Stock | `before_validation` |
| 2.7 | Item 削除で Stock 削除 | Item / FK | `dependent: :destroy` + `on_delete: :cascade` |
| 3.1 | Location 属性・一意 | Location | presence / uniqueness + UNIQUE |
| 3.2 | Box 属性 | Box | `belongs_to :location` + presence |
| 3.3 | Location 内で Box 名一意 | Box | `uniqueness: { scope: :location_id }` + 複合 UNIQUE |
| 3.4 | 別 Location なら同名可 | Box | 同上（scope 付き） |
| 3.5 | Stock 参照中の削除拒否 | Location / Box | `restrict_with_error` + FK |
| 3.6 | Box を持つ Location 削除拒否 | Location | `restrict_with_error` |
| 3.7 | 名前順取得 | Location / Box | `scope :ordered` |
| 4.1 | ShoppingListItem 属性 | ShoppingListItem | カラム定義 |
| 4.2 | Item 名の補完 | ShoppingListItem | `before_validation` |
| 4.3 | 未購入/購入済みの取得 | ShoppingListItem | `scope :unpurchased / :purchased` |
| 4.4 | 購入済みにする | ShoppingListItem | `mark_purchased!` |
| 4.5 | 未購入に戻す | ShoppingListItem | `mark_unpurchased!` |
| 4.6 | 未購入重複の拒否 | ShoppingListItem | 条件付き uniqueness + 部分 UNIQUE index |
| 4.7 | 数量 > 0 | ShoppingListItem | numericality + CHECK |
| 4.8 | Item 削除で紐づけ解除 | Item / FK | `dependent: :nullify` + `on_delete: :nullify` |
| 5.1 | 合計量 | Item | `#total_quantity` |
| 5.2 | 直近期限 | Item | `#earliest_expires_on` |
| 5.3, 5.4 | 在庫少なめ判定 | Item | `#low_stock?` |
| 5.5 | 期限スコープ | Stock | `scope :expiring_within`, `scope :by_expiry` |
| 6.1〜6.3 | DB 制約・インデックス | migrations | 後述 Physical Data Model |
| 6.4 | schema.rb | db/schema.rb | `db:migrate` で再生成しコミット |
| 6.5 | モデルテスト | test/models | 後述 Testing Strategy |
| 6.6 | スコープ境界 | — | 差分レビュー |

## Components and Interfaces

### 概要

| Component | Layer | Intent | Req Coverage | Dependencies |
|---|---|---|---|---|
| Item | Model | 備蓄品目と集計 | 1.x, 2.2, 2.7, 4.8, 5.1–5.4 | Stock (P0), ShoppingListItem (P1) |
| Stock | Model | 在庫内訳（数量・期限・場所・箱） | 2.x, 5.5 | Item (P0), Location/Box (P1) |
| Location | Model | 収納場所 | 3.1, 3.5–3.7 | Box, Stock |
| Box | Model | 場所内の箱 | 3.2–3.5, 3.7 | Location (P0) |
| ShoppingListItem | Model | 買い物リスト項目 | 4.x | Item (P1, 任意) |

### Model

#### Item

| Field | Detail |
|---|---|
| Intent | 備蓄対象の品目。在庫内訳の集計窓口 |
| Requirements | 1.1–1.7, 2.2, 2.7, 4.8, 5.1–5.4 |

**Responsibilities & Constraints**
- 名前は前後空白を除去して一意。カテゴリは固定 5 値（`food` / `daily` / `drink` / `disaster` / `other`）。
- 集計メソッドは関連がロード済み（`includes(:stocks)`）ならメモリ上で計算し、N+1 を避ける。

##### Service Interface
```ruby
class Item < ApplicationRecord
  CATEGORY_LABELS: Hash[Symbol, String]   # { food: "食品", daily: "日用品", drink: "飲料", disaster: "防災", other: "その他" }

  has_many :stocks, dependent: :destroy
  has_many :shopping_list_items, dependent: :nullify
  enum :category, { food:, daily:, drink:, disaster:, other: } (string-backed), default: :other, validate: true
  normalizes :name, with: strip

  def total_quantity -> BigDecimal          # Stock 無しは 0
  def earliest_expires_on -> Date | nil     # 期限付き Stock 無しは nil
  def low_stock? -> Boolean                 # total_quantity <= (low_stock_threshold || 0)
end
```
- Preconditions: なし（未保存 Item でも 0 / nil / true を返す）
- Postconditions: 副作用なし（読み取りのみ）

#### Stock

| Field | Detail |
|---|---|
| Intent | Item の在庫 1 単位（場所・箱・期限ごとの内訳行） |
| Requirements | 2.1, 2.3–2.6, 5.5 |

##### Service Interface
```ruby
class Stock < ApplicationRecord
  belongs_to :item
  belongs_to :location, optional: true
  belongs_to :box, optional: true

  validates :quantity, presence, numericality >= 0
  validate  :box_must_belong_to_location     # errors[:box]
  before_validation :fill_location_from_box   # location ||= box.location

  scope :expiring_within, ->(days, today: Date.current) { expires_on <= today + days }  # 期限切れも含む、期限 NULL は除外
  scope :by_expiry, -> { order(expires_on ASC NULLS LAST, id ASC) }
end
```
- `expiring_within` は既に期限切れのものも含む（状態表示で「期限切れ」「期限間近」をまとめて抽出するため）。`today:` は テスト容易性のためキーワード引数で注入可能。

#### Location

```ruby
class Location < ApplicationRecord
  has_many :boxes,  dependent: :restrict_with_error
  has_many :stocks, dependent: :restrict_with_error
  normalizes :name, with: strip
  validates :name, presence, uniqueness
  scope :ordered, -> { order(:name) }
end
```
- `icon` は Material Symbols のアイコン名（例: `kitchen`）。FIX UI の場所表示用。値の妥当性は検証しない（表示側で未設定時の既定アイコンを使う）。

#### Box

```ruby
class Box < ApplicationRecord
  belongs_to :location
  has_many :stocks, dependent: :restrict_with_error
  normalizes :name, with: strip
  validates :name, presence, uniqueness: { scope: :location_id }
  scope :ordered, -> { order(:name) }
end
```

#### ShoppingListItem

```ruby
class ShoppingListItem < ApplicationRecord
  belongs_to :item, optional: true
  normalizes :name, with: strip
  before_validation :fill_name_from_item          # name が blank かつ item あり
  validates :name, presence
  validates :quantity, numericality > 0, allow_nil
  validates :item_id, uniqueness (where purchased_at IS NULL), allow_nil, if: 未購入

  scope :unpurchased, -> { where(purchased_at: nil).order(:created_at) }
  scope :purchased,   -> { where.not(purchased_at: nil).order(purchased_at: :desc) }

  def purchased? -> Boolean
  def mark_purchased!(at: Time.current) -> true   # 失敗時 ActiveRecord::RecordInvalid
  def mark_unpurchased! -> true                    # 重複未購入があれば RecordInvalid
end
```
- `item` を任意にするのは、在庫管理していない物（例: 電池をまだ登録していない）も買い物リストに入れられるようにするため。

## Data Models

### Domain Model
- 集約ルート: **Item**（Stock は Item に従属しライフサイクルを共有）、**Location**（Box を従属）。
- **ShoppingListItem** は独立集約。Item への参照は弱参照（Item 削除後も名前で残る）。
- 不変条件:
  - Stock.quantity >= 0
  - Stock.box が存在するなら Stock.location == Stock.box.location
  - 1 Item につき未購入の ShoppingListItem は高々 1 件

### Physical Data Model

| Table | Column | Type | Null | Default | Constraint / Index |
|---|---|---|---|---|---|
| items | name | string | NO | | UNIQUE `index_items_on_name` |
| | category | string | NO | `'other'` | INDEX `index_items_on_category` |
| | unit | string | YES | | |
| | note | text | YES | | |
| | low_stock_threshold | decimal(10,2) | YES | | CHECK `low_stock_threshold >= 0` |
| locations | name | string | NO | | UNIQUE |
| | icon | string | YES | | |
| boxes | location_id | bigint | NO | | FK → locations (restrict), INDEX |
| | name | string | NO | | UNIQUE (location_id, name) |
| stocks | item_id | bigint | NO | | FK → items **ON DELETE CASCADE**, INDEX |
| | location_id | bigint | YES | | FK → locations (restrict), INDEX |
| | box_id | bigint | YES | | FK → boxes (restrict), INDEX |
| | quantity | decimal(10,2) | NO | 0 | CHECK `quantity >= 0` |
| | expires_on | date | YES | | INDEX |
| shopping_list_items | item_id | bigint | YES | | FK → items **ON DELETE SET NULL**, INDEX |
| | name | string | NO | | |
| | quantity | decimal(10,2) | YES | | CHECK `quantity IS NULL OR quantity > 0` |
| | purchased_at | datetime | YES | | INDEX; 部分 UNIQUE `(item_id) WHERE purchased_at IS NULL AND item_id IS NOT NULL` |

全テーブルに `created_at` / `updated_at`（NOT NULL）。

**型選定の理由**
- `decimal(10,2)`: 「1/4 残り」（0.25）を誤差なく保持。小数第 2 位までで家庭用途には十分（1/3 は 0.33 に丸め、表示側で分数化）。
- `category` を string にするのは DB 上の可読性と、将来の値追加時に整数の並び順へ依存しないため。
- `expires_on` は date（時刻は不要）。

**マイグレーション分割**（依存順）
1. `create_items`
2. `create_locations`
3. `create_boxes`
4. `create_stocks`
5. `create_shopping_list_items`

### Data Contracts & Integration
- 後続チケット向けの読み取り契約: `Item.includes(:stocks)` で一覧を取得し、`#total_quantity` / `#earliest_expires_on` / `#low_stock?` を参照する。内訳は `item.stocks.includes(:location, :box).by_expiry`。
- 写真: TICKET-012 で `has_one_attached :photo` を Item に追加予定（本チケットではカラムを追加しない。Active Storage は独自テーブルを使うため items へのカラム追加は不要）。

## Error Handling

### Error Strategy
- アプリ層: バリデーション失敗は `errors` に格納し `save` が false / `save!` が `ActiveRecord::RecordInvalid`。
- 削除拒否: `restrict_with_error` により `destroy` が false を返し `errors[:base]` にメッセージ。
- DB 層: バリデーションを回避した書き込み（`update_column`, 並行登録）は NOT NULL / CHECK / UNIQUE / FK 違反として `ActiveRecord::NotNullViolation` / `StatementInvalid(CheckViolation)` / `RecordNotUnique` / `InvalidForeignKey` を送出する。コントローラ側（後続チケット）で `RecordNotUnique` を捕捉し再表示する想定。

### Error Categories and Responses

| ケース | 層 | 結果 |
|---|---|---|
| 名前空・重複 | App | `errors[:name]` |
| カテゴリ不正値 | App | `errors[:category]`（`validate: true` により ArgumentError ではなくエラー） |
| 数量負 | App / DB | `errors[:quantity]` / CheckViolation |
| 箱と場所の不一致 | App | `errors[:box]` |
| Stock 参照中の Location/Box 削除 | App / DB | `destroy` false + `errors[:base]` / InvalidForeignKey |
| 未購入重複 | App / DB | `errors[:item_id]` / RecordNotUnique |

### Monitoring
- 特別な監視は追加しない（Rails ログ標準）。

## Testing Strategy

### Unit Tests（test/models）
- `ItemTest`: 必須・一意・空白除去・カテゴリ既定値/不正値・しきい値負・`total_quantity`（0 件 / 複数 / 小数 / ロード済み）・`earliest_expires_on`（nil 含む）・`low_stock?`（しきい値あり/なし）・削除で Stock 削除・ShoppingListItem の nullify
- `StockTest`: 必須項目・数量負/小数・箱補完・箱と場所の不一致・`expiring_within`・`by_expiry`（NULL 末尾）
- `LocationTest`: 必須・一意・`ordered`・Box/Stock があると削除不可・何も無ければ削除可
- `BoxTest`: Location 必須・Location 内一意・別 Location で同名可・Stock があると削除不可
- `ShoppingListItemTest`: 名前補完・必須・数量 > 0・`mark_purchased!` / `mark_unpurchased!`・スコープ・未購入重複拒否・購入済みなら同 Item 再登録可
- DB 制約テスト: 代表として `update_column` / `insert` で CHECK・UNIQUE が効くことを確認（Req 6.1, 6.2）

### Fixtures
- `test/fixtures/{items,stocks,locations,boxes,shopping_list_items}.yml` に最小のサンプル（牛乳 / 冷蔵庫 等）。各テストクラスで `fixtures :all` を宣言。

### TDD サイクル（実装順）
1. Location → 2. Box → 3. Item（属性） → 4. Stock → 5. Item 集計 → 6. ShoppingListItem → 7. DB 制約テスト → 8. Refactor
各単位で「テスト追加（Red: テーブル/モデル未定義で失敗）→ マイグレーション + モデル（Green）→ 整理（Refactor）」。

## Security Considerations
- Mass assignment は Strong Parameters（後続のコントローラ）で制御する。モデルは `attr_accessible` 相当を持たない。
- 名前・メモは任意文字列。XSS 対策は ERB の自動エスケープに依存（表示側）。
- `icon` は表示時にクラス名ではなくテキストノードとして出力する前提（Material Symbols はリガチャ）。属性値として埋め込む場合はエスケープ必須である旨を後続へ申し送る。
- 認証・テナント分離は MVP 外。マルチユーザー化時は各集約ルートに `household_id` を追加する（Migration Strategy 参照）。

## Performance & Scalability
- 家庭用途で件数は数百〜数千行規模。インデックスは FK・`expires_on`・`category`・`purchased_at` に限定し、過剰な複合インデックスは作らない。
- 一覧での N+1 回避: `#total_quantity` / `#earliest_expires_on` はロード済み関連をメモリ集計する。未ロード時は `SUM` / `MIN` の 1 クエリ。
- 一覧で大量件数になった場合は `counter_cache` 相当（合計量のキャッシュ列）を検討（現時点では不要）。

## Migration Strategy
- 新規テーブル作成のみで既存データへの影響なし。ロールバックは各マイグレーションの `change` で可逆。
- 将来拡張: `household_id`（マルチユーザー）、`items.barcode`、Active Storage（TICKET-012）はいずれも追加マイグレーションで対応可能。

## Supporting References
- `research.md`（オプション比較・意思決定）
- `docs/ui/stock-list-fixed.html`
