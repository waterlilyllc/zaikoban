# Technical Design — seed-data

## Overview

本設計は、`bin/rails db:seed` で在庫番のデモデータ（場所・箱・備蓄アイテム・在庫・買い物リスト）を冪等に投入する仕組みを定義する。ロジックは `lib/demo_seed.rb` の `DemoSeed` クラスに集約し、`db/seeds.rb` はそれを呼び出して結果を表示するだけにする。実行日・実行環境・許可フラグを注入可能にして、Minitest から直接検証する。

**Purpose**: 一覧・詳細/内訳・買い物リスト・状態表示の各画面が「状態のバリエーションが揃ったデータ」で成立するようにする。
**Users**: 開発者・デモ実施者（`db:seed` 実行者）、後続 UI チケットの実装者。
**Impact**: `db/seeds.rb` の置き換えと `lib/demo_seed.rb` / `test/lib/demo_seed_test.rb` の追加のみ。スキーマ・View・Controller・Route は変更しない。

### Goals
- 期限 5 種・数量 4 種・買い物 2 状態のバリエーションを持つ現実的な日本語データを投入する
- 同日中の再実行で件数・属性が完全一致する（冪等）。手動変更は seed 定義値に戻る
- production では `ALLOW_DEMO_SEED=1` が無い限り何もせず失敗する
- 全要件をローダー単位のテストで検証する

### Non-Goals
- `config.time_zone` の変更（現状 UTC。JST 化は別チケットで判断）
- 写真データ（TICKET-012）
- seed 定義外レコードの掃除・大量データ生成（性能検証用データ）
- rake タスク（`db:seed:demo` 等）の新設

## Architecture

### Existing Architecture Analysis
- `lib/` はオートロード対象（`config.autoload_lib(ignore: %w(assets tasks))`）。既存の `lib/design_tokens.rb` ↔ `test/lib/design_tokens_test.rb` と同じ配置にする。
- モデルの不変条件（Stock の箱/場所整合、未購入 ShoppingListItem の Item 一意、数量 CHECK 等）は TICKET-021 で実装済み。seed はそれらを通して書き込む（`save!`）。

### Architecture Pattern & Boundary Map

```mermaid
flowchart LR
    Rake["bin/rails db:seed"] --> Seeds["db/seeds.rb<br/>(委譲 + 結果表示)"]
    Seeds --> DemoSeed["DemoSeed (lib/demo_seed.rb)"]
    Test["test/lib/demo_seed_test.rb"] --> DemoSeed
    DemoSeed -->|"ガード: env / ALLOW_DEMO_SEED"| Guard{production?}
    Guard -- 不許可 --> Err[ProductionNotAllowed]
    Guard -- 許可 --> Tx["transaction"]
    Tx --> L[Location] --> B[Box] --> I[Item] --> S[Stock] --> SL[ShoppingListItem]
```

**境界**: 本チケットが所有するのは `db/seeds.rb`, `lib/demo_seed.rb`, `test/lib/demo_seed_test.rb`, `.kiro/specs/seed-data/`。

### Technology Stack

| Layer | Choice | Role | Notes |
|---|---|---|---|
| Loader | Ruby 3.2 / Rails 7.1 Active Record | 定義データのアップサート | `Data.define` で結果値オブジェクト |
| Test | Minitest（`ActiveSupport::TestCase`） | 振る舞い検証 | 追加 gem なし |

## System Flows

```mermaid
sequenceDiagram
    participant R as db/seeds.rb
    participant D as DemoSeed
    participant DB as PostgreSQL
    R->>D: DemoSeed.call
    D->>D: guard!(env, allow)
    alt production かつ未許可
        D-->>R: raise ProductionNotAllowed（DB 変更なし）
    else 許可
        D->>DB: BEGIN
        loop Location → Box → Item → Stock → ShoppingListItem
            D->>DB: find_or_initialize_by(自然キー) + 定義値で assign + save!
        end
        D->>DB: COMMIT（例外時は ROLLBACK）
        D-->>R: Result(件数)
        R->>R: puts 件数サマリ
    end
```

## Requirements Traceability

| Req | 概要 | 手段 |
|---|---|---|
| 1.1–1.3 | 場所・箱・アイコン | `LOCATIONS` / `BOXES` 定義 + upsert |
| 2.1–2.5 | 品目・カテゴリ網羅・FIX カード・内訳・箱有無 | `ITEMS`（stocks 入れ子）定義 |
| 3.1–3.5 | 期限 5 種 | `expires_in`（日数オフセット / nil） |
| 3.6 | 相対日付 | `today:` 注入、`today + expires_in` |
| 4.1–4.5 | 数量 0・端数・少なめ/十分・しきい値有無 | `ITEMS` 定義 |
| 5.1–5.4 | 買い物 未購入/購入済み・紐づけ有無・少なめ品目 | `SHOPPING_LIST_ITEMS` 定義 |
| 6.1–6.3 | 冪等・定義値に戻す・定義外は触らない | 自然キー upsert |
| 6.4 | ロールバック | `ApplicationRecord.transaction` + `save!` |
| 7.1–7.3 | production ガード | `guard!` |
| 7.4 | 結果の返却・表示 | `Result` + `db/seeds.rb` の `puts` |
| 8.1–8.3 | ローダー分離・テスト・スコープ | `lib/demo_seed.rb` + `test/lib` |

## Components and Interfaces

### DemoSeed（lib/demo_seed.rb）

| Field | Detail |
|---|---|
| Intent | デモデータ定義と冪等投入 |
| Requirements | 1.x–8.x |

##### Service Interface
```ruby
class DemoSeed
  ALLOW_ENV = "ALLOW_DEMO_SEED"
  class ProductionNotAllowed < StandardError; end

  # 投入後の各モデル件数（DB 全体の件数）
  Result = Data.define(:locations, :boxes, :items, :stocks, :shopping_list_items) do
    def summary -> String   # "場所 4 / 箱 4 / アイテム 12 / 在庫 13 / 買い物リスト 4"
  end

  def self.call(**options) -> Result
  def initialize(today: Date = Date.current, env: ActiveSupport::EnvironmentInquirer = Rails.env,
                 allow: String | nil = ENV[ALLOW_ENV])
  def call -> Result   # raise ProductionNotAllowed / ActiveRecord::RecordInvalid
end
```
- Preconditions: TICKET-021 のスキーマが適用済み。
- Postconditions: 定義レコードが定義値どおりに存在する。定義外レコードは不変。
- `allow` は文字列 `"1"` のときのみ許可（`"true"` 等は不許可。誤設定を避けるため厳格に）。

##### データ定義（定数・frozen）

自然キー（冪等化キー）:

| モデル | キー | 上書きする属性 |
|---|---|---|
| Location | name | icon |
| Box | (location, name) | — |
| Item | name | category, unit, note, low_stock_threshold |
| Stock | (item, location, box) | quantity, expires_on |
| ShoppingListItem | (name, item) | quantity, purchased_at |

**場所・箱**

| 場所 | icon | 箱 |
|---|---|---|
| 冷蔵庫 | kitchen | — |
| パントリー | shelves | 食品ストック箱、飲料ケース |
| 洗面所 | wash | 洗剤ストック |
| 押し入れ | door_sliding | 防災ボックス |

**アイテム・在庫**（期限は実行日からの日数、`—` は期限なし）

| Item | カテゴリ | 単位 | しきい値 | 在庫（場所 / 箱 / 数量 / 期限） | 意図 |
|---|---|---|---|---|---|
| 牛乳 | drink | 本 | 1 | 冷蔵庫 / — / 0.25 / +2 | FIX カード再現・端数・2〜3 日・少なめ |
| 卵 | food | 個 | 4 | 冷蔵庫 / — / 6 / +6 | 1 週間以内・十分 |
| ヨーグルト | food | 個 | — | 冷蔵庫 / — / 2 / −1 | 期限切れ・しきい値なし |
| お米 | food | kg | 2 | パントリー / 食品ストック箱 / 5 / +180 | 遠い・十分 |
| パスタ | food | 袋 | 1 | パントリー / 食品ストック箱 / 3 / +365 | 遠い |
| 麦茶パック | drink | 袋 | — | パントリー / 飲料ケース / 1 / +7 | 1 週間以内（境界） |
| 保存水 2L | disaster | 本 | 6 | 押し入れ / 防災ボックス / 12 / +900、パントリー / 飲料ケース / 4 / +200 | 複数内訳・十分 |
| サバ缶 | disaster | 缶 | 3 | 押し入れ / 防災ボックス / 2 / +700 | 少なめ（しきい値以下） |
| 単三電池 | disaster | 本 | 4 | 押し入れ / 防災ボックス / 8 / — | 期限なし・十分 |
| トイレットペーパー | daily | ロール | 4 | 洗面所 / — / 0 / — | 数量 0・在庫切れ |
| ティッシュペーパー | daily | 箱 | 2 | 押し入れ / — / 5 / — | 十分 |
| 食器用洗剤 | daily | 本 | 1 | 洗面所 / 洗剤ストック / 0.5 / — | 端数・少なめ |

**買い物リスト**

| name | Item | 数量 | 状態 |
|---|---|---|---|
| トイレットペーパー | トイレットペーパー | 1 | 未購入 |
| 牛乳 | 牛乳 | 2 | 未購入 |
| キッチンペーパー | （なし） | — | 未購入 |
| 卵 | 卵 | 1 | 購入済み（前日 18:00） |

件数: 場所 4 / 箱 4 / アイテム 12 / 在庫 13 / 買い物 4。

### db/seeds.rb
- `DemoSeed.call` を呼び、`Result#summary` を `puts` する。それ以外のロジックを持たない。

## Data Models
スキーマ変更なし（TICKET-021 の 5 テーブルを使用）。

## Error Handling

| ケース | 挙動 |
|---|---|
| production かつ `ALLOW_DEMO_SEED != "1"` | `ProductionNotAllowed`（メッセージに `ALLOW_DEMO_SEED=1 bin/rails db:seed` を含む）。DB 変更なし。`db:seed` は非 0 終了 |
| 定義がモデル制約に違反（将来のモデル変更等） | `ActiveRecord::RecordInvalid` を送出し、トランザクション全体をロールバック |
| 利用者が同 Item の未購入項目を別名で追加済み | 部分一意制約により `RecordInvalid` / `RecordNotUnique` → ロールバック（既知の制約。PR で申し送り） |

## Testing Strategy

`test/lib/demo_seed_test.rb`（setup で 5 テーブルを `delete_all` し、他テストの fixtures の影響を排除。トランザクショナルテストで自動ロールバック）。

- 件数（4 / 4 / 12 / 13 / 4）と `Result` の値・`summary`
- 冪等: 2 回実行で件数・属性スナップショットが一致
- 手動変更（数量・期限・購入日時）が再実行で定義値に戻る
- 定義外レコード（別 Item・別 Location）が残り変更されない
- 期限 5 種・数量 4 種・しきい値有無・`low_stock?` true/false の存在
- カテゴリ 4 種網羅、FIX カード（牛乳/冷蔵庫/0.25/+2）、複数内訳 Item、箱あり/なし在庫
- 買い物: 未購入/購入済み、紐づけ有無、少なめ Item が未購入に含まれる
- `today:` 注入で期限が相対計算される
- production ガード（不許可で例外・DB 不変 / 許可で実行 / development は無条件）
- ロールバック: 途中失敗時に部分データが残らない
- `db/seeds.rb` の読み込みで DemoSeed が実行される

### TDD サイクル（実装順）
1. production ガード → 2. 場所・箱 → 3. アイテム・在庫 → 4. 買い物リスト → 5. 冪等・定義値復元・定義外不変・ロールバック → 6. バリエーション網羅 → 7. `db/seeds.rb` 委譲 → 8. Refactor

## Security Considerations
- 本番誤投入を環境変数の明示許可で防ぐ（厳格に `"1"` のみ）。
- seed データに個人情報・秘密情報は含めない。

## Performance & Scalability
- 約 40 レコード。各レコード 1〜2 クエリで、1 秒未満で完了する。`insert_all` 等の最適化は不要（バリデーションを通すことを優先）。

## Migration Strategy
- 既存の `db/seeds.rb` はコメントのみのため置き換え。ロールバック手段は不要（定義レコードを手動削除すれば元に戻る）。
