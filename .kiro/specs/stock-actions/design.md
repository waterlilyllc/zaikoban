# Design Document — stock-actions

## Overview
**Purpose**: 在庫 1 件に対する「使う」「補充」を、行ロック付きのサービスとして実装する。アイテム詳細の内訳行と、備蓄一覧のカードから操作する。

**Users**: 家庭の備蓄の残量を日々更新する利用者。

**Impact**:
- ルートに `POST /stocks/:stock_id/consumption`、`POST /stocks/:stock_id/replenishment` を追加する。
- 詳細ヘッダーの非活性ボタン（使う・補充）を、行ごとの操作に置き換える。

### Goals
- 増減の規則（既定量、端数、0 / 上限の境界）を `StockAdjustment` に集約し、網羅的に単体テストする。
- JS なしで動かす（`button_to` → POST → 303 → トースト）。
- 同時操作でも数量を壊さない（`with_lock`）。

### Non-Goals
- 買い物リストへの追加（#51 で実装済み。通知で案内するだけ）
- 量を入力する UI（`amount` パラメータは受け付けるが、画面のボタンは既定量）
- 非同期更新（Turbo Stream）、取り消し（undo）

## Architecture

```mermaid
graph TB
  RowBtn[items/_breakdown_stock button_to] -->|POST| CC[Stocks::ConsumptionsController#create]
  RowBtn2[items/_breakdown_stock button_to] -->|POST| RC[Stocks::ReplenishmentsController#create]
  CardBtn[stocks/_stock_card 使った button_to] -->|POST| CC
  CC --> SA[StockAdjustment.consume]
  RC --> SA2[StockAdjustment.replenish]
  SA --> L[stock.with_lock]
  CC --> MSG[StockAdjustment::Result → 通知文]
  CC -->|303 redirect_back_or_to item_path| Back[操作元]
```

### ルート（stocks の行のみ）

```ruby
resources :stocks, only: %i[index new create] do
  scope module: :stocks do
    resource :consumption, only: :create   # POST /stocks/:stock_id/consumption
    resource :replenishment, only: :create # POST /stocks/:stock_id/replenishment
  end
end
```

単一の `adjustments` ではなく、操作ごとの単数リソースにした理由は research.md のとおりである（#51 の `resource :purchase` と同じ流儀で、コントローラが分岐しない）。

## Components & Interface Contracts

### StockAdjustment（`app/services/stock_adjustment.rb`）

```ruby
module StockAdjustment
  DEFAULT_STEP = BigDecimal("1")
  SCALE = 2
  LIMIT = BigDecimal("100000000") # decimal(10,2) の上限（これ未満）

  # @!attribute status [Symbol] :consumed / :replenished / :empty / :invalid_amount / :too_large
  # @!attribute stock [Stock] 操作後（失敗時は操作前）の在庫
  # @!attribute amount [BigDecimal, nil] 実際に増減した量
  Result = Data.define(:status, :stock, :amount) { def success? = status.in?(%i[consumed replenished]) }

  # @param stock [Stock]
  # @param amount [String, Numeric, nil] nil / 空なら既定量
  def self.consume(stock, amount: nil) # => Result
  def self.replenish(stock, amount: nil) # => Result
  # @return [BigDecimal, nil] 正の数・小数第 2 位までなら値、それ以外は nil（全角は NFKC で半角にする）
  def self.parse_amount(amount)
end
```

**規則**:
- `consume`
  - `amount` が不正なら `:invalid_amount`（DB を変更しない）。
  - それ以外は `stock.with_lock` の中で行を再読み込みする。数量が 0 なら `:empty`、そうでなければ `used = min(step, quantity)`、`quantity -= used` を保存して `:consumed` にする。
  - 既定量 1 で残りが 1 未満なら、残り全部（`min`）になる。
- `replenish`
  - `amount` が不正なら `:invalid_amount`。
  - `with_lock` の中で `quantity + step >= LIMIT` なら `:too_large`、そうでなければ保存して `:replenished` にする。
- `with_lock` は行を `FOR UPDATE` で再読み込みするので、古いインスタンスから操作しても最新の値で計算される。

### Stocks::ConsumptionsController / Stocks::ReplenishmentsController

```ruby
# POST /stocks/:stock_id/consumption   params: amount（任意）
# POST /stocks/:stock_id/replenishment params: amount（任意）
def create
  stock = Stock.includes(:item).find(params[:stock_id]) # 無ければ 404
  result = StockAdjustment.consume(stock, amount: params[:amount])
  redirect_back_or_to item_path(stock.item), status: :see_other, allow_other_host: false, **flash_for(result)
end
```

**通知文**（`StockAdjustmentMessage.for(result)` → `{ notice: } / { alert: }`）

| status | 種類 | 文 |
|---|---|---|
| consumed | notice | 「牛乳を1本使いました（残り 1/4本）」。品目が要補充なら「。在庫が少なくなりました。買い物リストに追加できます」を添える |
| replenished | notice | 「牛乳を1本補充しました（残り 2本）」 |
| empty | alert | 「牛乳はもう残っていません」 |
| invalid_amount | alert | 「量は0より大きい数（小数第2位まで）で指定してください」 |
| too_large | alert | 「牛乳をこれ以上補充できません（量が大きすぎます）」 |

- 量は `QuantityLabel.call(x, unit, fractions: true)` で表す。
- 「残り」の後ろには全角の括弧と空白を置く。
- 戻り先は、同一ホストの Referer があればそれ、無ければ品目の詳細である。

### UI

**`items/_breakdown_stock`**（行）
- 数量・期限の右側に、「使う」「補充」の `button_to` を置く（`min-h-11 min-w-11` = 44px）。
- アクセシブルな名前は「使う：牛乳（冷蔵庫 / 防災ボックス、1/4本）」。視覚上のラベルは「使う」で、詳細は `sr-only` にする。
- `data-stock-action="use|restock"`、`data-stock-id` を付ける。
- 数量 0 の行の「使う」は、`aria-disabled="true"` と `opacity-60` を付ける。押すと警告が返る（JS なしで安全に倒すため、`disabled` にはしない）。

**`ItemBreakdown::StockEntry`**: `item_name`（`ItemBreakdown.new(..., item_name:)`）、`place_name`（`LocationLabel.name(stock)`）、`empty?` を追加する。

**`items/_actions`**: 使う・補充の非活性ボタンと「準備中」の注記を削除し、「買い物に追加」だけを残す。`ItemsHelper::ITEM_ACTIONS` も `add_to_shopping_list` だけにする。

**`stocks/_stock_card`**（「使った」ボタンのみ）
- `stock.use_path`（`StockCardPresenter#use_path`）があれば、`button_to` で POST する。
- アクセシブルな名前は「使った：牛乳（冷蔵庫）」。
- `data-testid` / `data-stock-action="use"` / 見た目は維持する。
- `use_path` が nil（未保存）なら、従来の `type="button"` のままにする。

## Error Handling
| ケース | 応答 |
|---|---|
| 在庫が存在しない | 404 |
| 数量 0 で使う | 303 + alert、数量は不変 |
| amount が "abc" / "0" / "-1" / "0.001" | 303 + alert、数量は不変 |
| 補充で上限超え | 303 + alert、数量は不変 |
| 外部ホストの Referer | 品目の詳細へ戻る |
| CSRF トークンなし | 422（ActionController::InvalidAuthenticityToken。test 環境では forgery protection を有効にして確認する） |

## Non-Functional Requirements
- **セキュリティ**:
  - POST のみで、CSRF トークン（`button_to` が自動で付ける）を使う。
  - オープンリダイレクトは防ぐ（`allow_other_host: false`）。
  - 品名は flash を経由してトーストで表示され、ERB でエスケープされる。
- **性能**: 1 操作あたりのクエリは、find + lock 再読み込み + update + 要補充判定の合計程度で、件数に依存しない。
- **アクセシビリティ**:
  - ボタンは 44px 以上で、`focus_ring_class` を付ける。
  - アクセシブルな名前に、品名・場所・数量を含める。
  - 非活性の状態は `aria-disabled` で伝える。
  - 結果はトースト（`role=status` / `alert`、#40）で伝える。

## Testing Strategy
- **Unit `test/services/stock_adjustment_test.rb`**:
  - 既定量 1、残り 1 未満なら残り全部、端数（0.25）、0 で `:empty`
  - 不正な量（nil・空は既定量、"abc"・0・負・0.001 は不正、全角は可）
  - 補充の既定量・端数・上限
  - 古いインスタンスからの連続操作（ロック下の再読み込みで 0 未満にならない）
  - DB の値が変わること
- **Unit `test/services/stock_adjustment_message_test.rb`**: 各 status の文、要補充の追記
- **Request `test/controllers/stocks/consumptions_controller_test.rb` / `replenishments_controller_test.rb`**:
  - 成功（303・トースト・DB）、Referer に戻る、外部の Referer なら詳細へ
  - 404、警告、CSRF（forgery protection を有効にした状態）
- **View / request**:
  - 詳細の行のボタン（アクセシブルな名前、data 属性、44px、0 のときの aria-disabled）
  - 操作領域に使う・補充が無いこと
  - 一覧カードの「使った」が POST フォームになること（`stocks_view_test`）
- **Routing**: stocks の consumption / replenishment
