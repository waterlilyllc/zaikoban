# Technical Design — shopping-integration

## Overview

品目（Item）を他画面から買い物リストへ追加する窓口 `POST /shopping_list`（`ShoppingListItemsController#create`）を設ける。アイテム詳細の「買い物に追加」とホームの補充カードから、JavaScript なしのフォーム（`button_to`）で使う。同じ品目の未購入は 1 件という制約（TICKET-021）に従い、未購入が既にあるときは重複させずに「すでにある」ことを通知する。画面には「追加済み」の状態を表示し、買い物リストへのリンクにする。

**Purpose**: 「不足 → 買い物」の連携を 1 タップで行えるようにする。
**Users**: 在庫を見ながら買うものを決める利用者（モバイル優先）。
**Impact**:
- ルートの `only:` に `:create` を追加する。
- `ShoppingListItem` に複数品目をまとめて判定するメソッドを追加する。
- アイテム詳細の `_actions` を変更し、presenter にフィールドを 1 つ追加する。
- ホームの補充カードと `_section` に、カードの外に操作を置くための任意の差し込み口を追加する。
- `RestockItem` に `in_shopping_list` を追加する。

### Goals
- 冪等な追加（未購入が既にあれば作らない。DB の競合も同じ扱い）。
- 戻り先は操作元の画面（303）。トーストで結果を通知する。
- 「追加済み」の判定を品目数・在庫数に依らない一定のクエリ数で行う。

### Non-Goals
- 使う / 補充（TICKET-010）、購入時の在庫補充。
- ホームの実データ化（`DemoSource` の置き換え）、`HomeDashboard` のリファクタ。
- 買い物リスト画面からの手入力での追加（品目に紐づかない項目の作成）。

## Architecture

### Existing Architecture Analysis
- `ShoppingListItem`:
  - `fill_name_from_item` で、名前が空なら品目から補完する。
  - 未購入 item_id の一意検証と DB の部分一意インデックスがある。
- `ShoppingListItems::PurchasesController`（TICKET-016）: 303 + flash、`RecordInvalid` / `RecordNotUnique` の扱いの前例。
- `items/_actions`:
  - 3 つの非活性ボタン（`type=button`、`aria-disabled`）を持つ。
  - `data-item-action` / `data-item-id` が操作の契約になっている。
- `home/_section` はカード全体を `<a>` で包む。`HomeDashboard::RestockItem` は `Data.define` で、`DemoSource` の id は nil。

### Architecture Pattern & Boundary Map

```mermaid
flowchart LR
  subgraph Screens
    D[items/show<br/>_actions] -- "button_to POST /shopping_list<br/>item_id" --> C
    H[home/_restock<br/>_restock_action] -- "button_to POST /shopping_list<br/>item_id" --> C
  end
  C[ShoppingListItemsController#create] -- "Item.find / save!" --> M[(ShoppingListItem)]
  C -- "303 back + flash" --> Screens
  IC[ItemsController#show] -- "unpurchased_item_ids([id])" --> M
  IC --> P[ItemDetailPresenter<br/>in_shopping_list?]
  FS[将来の実データソース] -. "unpurchased_item_ids(ids)" .-> M
  FS -.-> R[RestockItem<br/>in_shopping_list]
```

- **判定ルールは 1 か所に置く**: 「未購入があるか」は `ShoppingListItem.unpurchased_item_ids` に集約し、詳細画面と将来のホーム実データソースが共有する。
- **presenter・値オブジェクトは DB にアクセスしない**: 判定結果は、コントローラ（またはデータソース）が計算して渡す。

### ルーティング

```ruby
resources :shopping_list_items, only: %i[index create], path: "shopping_list" do
  resource :purchase, only: %i[create destroy], module: :shopping_list_items
end
```
- `POST /shopping_list` → `shopping_list_items#create`（ヘルパーは `shopping_list_items_path`）。
- 差分は `only:` の 1 か所だけ。

### Technology Stack

| 層 | 選択 | 備考 |
|---|---|---|
| コントローラ | `ShoppingListItemsController#create` | 既存コントローラに追加 |
| 戻り先 | `redirect_back_or_to shopping_list_items_path, status: :see_other` | 別ホストの Referer は無視する（Rails 7.1 の既定） |
| モデル | `ShoppingListItem.unpurchased_item_ids(item_ids) -> Set<Integer>` | 1 クエリ。空の入力ではクエリを出さない |
| フォーム | `button_to`（hidden の `item_id` と CSRF トークン） | JS 不要 |
| 値オブジェクト | `HomeDashboard::RestockItem` に `in_shopping_list`（既定 false） | 既存の呼び出し（キーワード引数）はそのまま動く |

## System Flows

```mermaid
sequenceDiagram
  participant B as ブラウザ（JS なし）
  participant C as ShoppingListItemsController#create
  participant DB as DB
  B->>C: POST /shopping_list (item_id, [quantity], token)
  C->>DB: SELECT items WHERE id = item_id
  alt item_id なし
    C-->>B: 400
  else 品目なし
    C-->>B: 404
  else
    C->>DB: INSERT shopping_list_items（検証: 同じ品目の未購入が無いこと、数量 > 0）
    alt 作成
      C-->>B: 303 Referer（なければ /shopping_list）+ notice「〇〇を買い物リストに追加しました」
    else 未購入あり（RecordInvalid :taken / RecordNotUnique）
      C-->>B: 303 + notice「〇〇はすでに買い物リストにあります」
    else 数量が不正
      C-->>B: 303 + alert「〇〇を買い物リストに追加できませんでした（数量を確認してください）」
    end
  end
```

## Requirements Traceability

| 要件 | 実現 | 検証 |
|---|---|---|
| 1.1, 1.2 | `#create`: `ShoppingListItem.new(item:, quantity:)`（名前はモデルが補完） | request |
| 1.3 | `redirect_back_or_to` 303 + notice | request（Referer あり / なし） |
| 1.4 | Stock を参照しない | request（Stock.count 不変） |
| 2.1, 2.2 | `RecordInvalid`（`item_id :taken`）/ `RecordNotUnique` → notice | request（検証経路 + 競合のスタブ経路） |
| 2.3 | 購入済みのみなら一意検証を通る | request |
| 3.1, 3.2 | `Item.find` → 404、`params.require(:item_id)` → 400 | request |
| 3.3 | `RecordInvalid`（quantity）→ alert | request |
| 3.4 | 既定の `protect_from_forgery` | request（保護を一時的に有効化） |
| 3.5 | `redirect_back_or_to`（`allow_other_host: false`） | request（別ホストの Referer → fallback） |
| 3.6 | routes `only: %i[index create]` | routing |
| 4.1–4.3 | `items/_actions` | request（items#show の HTML） |
| 4.4 | `ItemsController#show` → `unpurchased_item_ids` | query count test |
| 5.1–5.4 | `home/_section` の `item_actions`、`home/_restock_action` | request（スタブしたデータソース） |
| 5.5 | `RestockItem#in_shopping_list`、`ShoppingListItem.unpurchased_item_ids` | value object / model test |
| 6.1–6.4 | 各 partial（sr-only の品名、`min-h-11`、`focus_ring_class`、`icon`） | request / token scan |

## Components and Interfaces

### ShoppingListItemsController#create

```ruby
# POST /shopping_list
# params: item_id [String] 必須 / quantity [String] 任意（> 0）
# @response 303 Referer || /shopping_list（flash notice / alert）, 400, 404, 422(CSRF)
def create; end
```
- 品名は `entry.name` から取る（モデルが品目から補完する）。flash はトースト側でエスケープされる。
- **事後条件**:
  - 作成時は、未購入の項目が 1 件増える。
  - 「すでにある」場合と不正な場合は、何も変更しない。

### ShoppingListItem.unpurchased_item_ids

```ruby
# @param item_ids [Array<Integer, nil>]
# @return [Set<Integer>] 未購入の買い物リスト項目を持つ item_id（nil は無視、空入力はクエリなし）
def self.unpurchased_item_ids(item_ids); end
```

### ItemDetailPresenter（フィールド追加のみ）

| 追加 | 型 | 説明 |
|---|---|---|
| `initialize(item, today:, in_shopping_list: false)` | — | コントローラが判定結果を渡す |
| `in_shopping_list?` | Boolean | 未購入の買い物リスト項目があるか |

`ItemsController#show`: `in_shopping_list: ShoppingListItem.unpurchased_item_ids([@item.id]).include?(@item.id)` を渡す（1 クエリ）。

### items/_actions（変更）

- 新しい locals: `item_name`、`in_shopping_list`（`show.html.erb` の render 行を 1 行変更する）。
- `add_to_shopping_list` の扱い:
  - 未追加: `button_to shopping_list_items_path, params: { item_id: }`。
    - `data-item-action` / `data-item-id` を維持する。
    - `aria-disabled` と、非活性用の opacity / cursor のクラスは付けない。
    - 中身は「買い物に追加」+ sr-only の品名。
    - `form: { class: "contents" }` でグリッドの配置を保つ。
  - 追加済み: `link_to shopping_list_items_path`。
    - `data-item-action="add_to_shopping_list" data-item-state="in_shopping_list"`。
    - アイコンは `shopping_cart_checkout`、ラベルは「買い物リストに追加済み」。
- `use` / `restock` は従来どおり非活性。注記は「使う・補充は準備中です」に変え、その 2 つだけが `aria-describedby` で参照する。
- タップ領域: 各セルに `min-h-11`（44px 以上）。

### HomeDashboard::RestockItem（フィールド追加のみ）

```ruby
# @!attribute in_shopping_list [Boolean] 未購入の買い物リスト項目があるか（既定 false。
#   実データソースは ShoppingListItem.unpurchased_item_ids でまとめて埋める）
RestockItem = Data.define(:id, :name, :quantity, :threshold, :unit, :in_shopping_list)
```
- `in_shopping_list?` を追加する。`DemoSource` は変更しない（既定値 false で生成される）。

### home/_section（任意の local 追加）

- `item_actions`: `Proc(item) -> String | nil`（省略可）。`<li>` 内のカードのリンク（`<a>`）の後ろに描画する。リンクとは兄弟要素になるため、操作要素は入れ子にならない。

### home/_restock_action（新規）

- `item.id` が nil の場合は、補充カード側で呼ばない（`_restock` の Proc で判定する）。
- 未追加: `button_to shopping_list_items_path, params: { item_id: item.id }`。
  - 表示は「買い物に追加」、sr-only で「<品名>を」を前置する。
  - 属性: `data-testid="restock-add-to-shopping"`。
- 追加済み: `link_to shopping_list_items_path`。
  - 表示は「追加済み」、sr-only で「<品名>は買い物リストに」を前置する。
  - 属性: `data-testid="restock-in-shopping-list"`。
- クラス: `min-h-11`、角丸のトークン配色、`focus_ring_class`。右寄せで、カードの直下に置く。

## Error Handling

| 事象 | 応答 | DB |
|---|---|---|
| item_id なし | 400（`ParameterMissing`） | 変更なし |
| 品目なし | 404 | 変更なし |
| 未購入あり（検証） | 303 + notice「すでにあります」 | 変更なし |
| 競合（`RecordNotUnique`） | 303 + notice「すでにあります」 | ロールバック |
| 数量が不正 | 303 + alert | 変更なし |
| CSRF 不正 | 422 | 変更なし |
| 別ホストの Referer | 303 /shopping_list | — |

## Testing Strategy
- **model**: `unpurchased_item_ids`。未購入のみ対象、購入済みと nil は除外、空入力ではクエリなし、1 クエリ。
- **request（shopping_list_items_controller_test）**:
  - routing（create の追加、既存ルートの維持）。
  - 作成: 数量あり / なし、名前の補完、Referer へ 303、Referer なしは fallback、Stock 不変。
  - 重複: 検証経路と競合経路（`ShoppingListItem` の `save!` をスタブ）。
  - 購入済みのみの場合は新規作成されること。
  - 404 / 400 / 数量不正 / CSRF / 別ホストの Referer。
- **request（items_controller_test）**:
  - 未追加ならボタン（form の action と hidden の item_id）、追加済みならリンク。
  - 使う / 補充は非活性のまま。
  - 判定がクエリ数一定であること。
  - 詳細画面から追加 → 戻ると「追加済み」になる、という一連の流れ。
- **request（home）**: スタブしたデータソースで、id あり（未追加 / 追加済み）と id なしを確認する。ボタンが `<a>` の中に無いことも確認する。
- **value object**: `RestockItem` の既定値と `in_shopping_list?`。
- **presenter**: `ItemDetailPresenter#in_shopping_list?`。
- **token scan**: 既存の home / items スキャンが新しい partial を自動で対象にする。

## Security Considerations
- CSRF は既定で保護され、`button_to` がトークンを出力する。
- 戻り先は Referer だが、別ホストは許可しない（オープンリダイレクトにならない）。
- 入力は `item_id` と `quantity` だけを明示的に読む（マスアサインメントなし）。

## Performance & Scalability
- 作成時のクエリ: Item の SELECT 1、一意検証の SELECT 1、INSERT 1。
- 詳細画面は +1 クエリ（EXISTS 相当）で、在庫・買い物履歴の件数に依らない。
- ホームはデモデータなので現状は追加クエリなし。実データ化の際は `unpurchased_item_ids(ids)` の 1 クエリで全カードを埋める。

## Accessibility
- 同じ画面に複数の追加ボタンがあっても、名前に品名を含めて区別できるようにする（sr-only で前置する）。
- 「追加済み」は文字で伝える。アイコンは `aria-hidden`。
- タップ領域は高さ 44px 以上。`focus-visible` のフォーカスリングを付ける。
- 非活性（使う / 補充）は `aria-disabled` + 注記で、フォーカスと読み上げが可能。
