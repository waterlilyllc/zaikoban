# Technical Design — shopping-check

## Overview

TICKET-015 の買い物リスト画面に、各項目の購入状態を 1 タップで切り替えるチェック操作を追加する。チェックは JavaScript を使わないフォーム送信（`button_to`）で実装する。サーバは `ShoppingListItem#mark_purchased!` / `#mark_unpurchased!` で状態を変更し、303 で買い物リストへリダイレクトする（POST-redirect-GET）。結果は TICKET-020 の flash トーストで通知する。

**Purpose**: 買い物中に「買ったもの」を即座に記録し、残りの買うものを明確にする。
**Users**: 買い物中のモバイル利用者（片手操作）と支援技術の利用者。
**Impact**: ルート（買い物リスト項目に従属する単数リソース `purchase`）を 1 つ追加し、状態変更コントローラを新設し、`_item` partial の状態表示をトグルボタンに差し替える。

### Goals
- 未購入 ⇄ 購入済みの切替を冪等な RESTful 操作として提供する（二重送信で状態が反転しない）。
- 未購入の一意制約に違反するときは警告トーストで知らせ、500 にしない。
- 44px 以上のタップ領域、`aria-pressed` のトグル、フォーカスリング、トークン準拠の UI。

### Non-Goals
- 購入時の在庫（Stock）補充（TICKET-017 / TICKET-010）。
- JavaScript による非同期更新（Turbo / fetch）。
- 項目の追加・削除・編集（TICKET-017 以降）。

## Architecture

### Existing Architecture Analysis
- `ShoppingListItemsController#index` は `ShoppingListItemPresenter` の配列を view に渡す（TICKET-015）。
- `_item.html.erb` には TICKET-016 向けの契約がある: `li#shopping_list_item_<id>`、`data-purchased`、差し替え位置 `[data-shopping-list-item-status]`。
- トーストは `redirect_to ..., notice:/alert:` を設定するだけで、レイアウトの `shared/toasts` が描画する。
- `ApplicationController` は `rescue_from` を持たない。`RecordNotFound` は Rails 標準で 404 になる。

### Architecture Pattern & Boundary Map

```mermaid
flowchart LR
  U[利用者] -- "POST / DELETE /shopping_list/:id/purchase<br/>(button_to + CSRF token)" --> PC[ShoppingListItems::PurchasesController]
  PC -- find --> M[(ShoppingListItem)]
  PC -- "mark_purchased! / mark_unpurchased!" --> M
  PC -- "303 + flash notice/alert<br/>#shopping_list_item_:id" --> L[ShoppingListItemsController#index]
  L --> V[_item: トグルボタン aria-pressed]
  L --> T[shared/toasts]
```

- **境界**: 一覧（`ShoppingListItemsController`）と状態変更（`ShoppingListItems::PurchasesController`）を分ける。TICKET-017 の項目追加（`ShoppingListItemsController#create`）と責務が混ざらない。
- **在庫には触れない**: コントローラは `ShoppingListItem` 以外のモデルを参照しない（要件 1.4）。

### Routing の決定

```ruby
resources :shopping_list_items, only: :index, path: "shopping_list" do
  resource :purchase, only: %i[create destroy], module: :shopping_list_items
end
```

| HTTP | パス | アクション | 意味 |
|---|---|---|---|
| POST | `/shopping_list/:shopping_list_item_id/purchase` | `shopping_list_items/purchases#create` | 購入済みにする（「購入」を作る） |
| DELETE | `/shopping_list/:shopping_list_item_id/purchase` | `shopping_list_items/purchases#destroy` | 未購入に戻す（「購入」を取り消す） |

- ヘルパーは `shopping_list_item_purchase_path(id)`。
- **選定理由**（research.md の案 A）:
  - 標準アクションだけで状態を表すリソースを扱える（Rails の「状態は従属リソースとして扱う」流儀）。
  - 送るメソッドで目的の状態が決まるので冪等になる。トグル（案 C）は二重送信で状態が反転する。
  - member アクション（案 B）の `purchase` / `unpurchase` は非標準のアクション名になる。
- routes.rb の差分は、既存行のブロック化で +2 行。

### Technology Stack

| 層 | 選択 | 備考 |
|---|---|---|
| ルーティング | Rails `resource`（単数）+ `module:` | 既存行へのブロック追加のみ |
| コントローラ | `ShoppingListItems::PurchasesController < ApplicationController` | `app/controllers/shopping_list_items/purchases_controller.rb` |
| フォーム | `button_to`（`load_defaults 7.1` により `<button type="submit">`、hidden `_method` / `authenticity_token`） | JS 不要 |
| 通知 | flash notice / alert（TICKET-020） | notice は polite、alert は role=alert |
| スタイル | DesignTokens + `icon` + `focus_ring_class` | トークンスキャン対象（既存の `shopping_list_items` view スキャン） |

## System Flows

```mermaid
sequenceDiagram
  participant B as ブラウザ（JS なし）
  participant P as PurchasesController
  participant DB as DB
  B->>P: DELETE /shopping_list/9/purchase (_method=delete, token)
  P->>DB: SELECT shopping_list_items WHERE id=9
  alt 見つからない
    P-->>B: 404
  else 購入済み
    P->>DB: UPDATE purchased_at = NULL（検証: 同 item の未購入が無いこと）
    alt 一意制約違反（RecordInvalid / RecordNotUnique）
      P-->>B: 303 /shopping_list#shopping_list_item_9 + alert
    else 成功
      P-->>B: 303 /shopping_list#shopping_list_item_9 + notice
    end
  else すでに未購入
    P-->>B: 303 + notice（変更なし）
  end
  B->>B: GET /shopping_list → トースト表示
```

## Requirements Traceability

| 要件 | 内容 | コンポーネント | 検証 |
|---|---|---|---|
| 1.1, 1.2 | 購入済みにして通知 | `PurchasesController#create` | request test |
| 1.3 | 購入済みへの再送信は冪等 | `#create` のガード（`purchased?` なら更新しない） | request test（purchased_at 不変） |
| 1.4 | 在庫を変更しない | `#create`（Stock 非参照） | request test（Stock.count 不変） |
| 2.1, 2.2 | 未購入に戻して通知 | `#destroy` | request test |
| 2.3 | 未購入への再送信は冪等 | `#destroy` のガード | request test |
| 2.4 | 一意制約違反 → alert | `#destroy` の rescue（`RecordInvalid` / `RecordNotUnique`） | request test（検証経路 + DB 例外のスタブ経路） |
| 3.1 | RESTful ルート・既存維持 | routes.rb | routing test |
| 3.2 | 404 | `find` → `RecordNotFound` | request test |
| 3.3 | CSRF | `ActionController::Base` の既定 + `button_to` のトークン | request test（保護を一時的に有効化）+ view test（hidden token） |
| 3.4 | GET 不可 | ルート未定義 | routing test / request test（404） |
| 3.5 | 303 + アンカー | `redirect_to ..., status: :see_other` | request test |
| 4.1–4.3 | 各項目にボタン、状態に応じたメソッド | `_item.html.erb` | view test |
| 4.4 | 44px 以上 | ボタンの `h-11 w-11`（44px） | view test（クラス） |
| 4.5 | アイコン + 打ち消し線 | `_item.html.erb` | view test |
| 4.6 | トークン準拠 | 既存トークンスキャン | token usage test |
| 5.1, 5.2 | トグル名・aria-pressed・アイコン非表示 | `_item` + `ShoppingListItemPresenter#toggle_label` | presenter / view test |
| 5.3 | フォーカスリング | `focus_ring_class` | view test |
| 5.4 | トースト通知 | flash（TICKET-020） | request test（follow_redirect! 後の `[data-testid=toast]`） |

## Components and Interfaces

### ShoppingListItems::PurchasesController

```ruby
# @route POST   /shopping_list/:shopping_list_item_id/purchase  → create
# @route DELETE /shopping_list/:shopping_list_item_id/purchase  → destroy
class ShoppingListItems::PurchasesController < ApplicationController
  before_action :set_shopping_list_item   # find(params[:shopping_list_item_id]) / 見つからなければ 404

  def create;  end  # 未購入なら mark_purchased!。notice「<品名>を購入済みにしました」
  def destroy; end  # 購入済みなら mark_unpurchased!。notice「<品名>を未購入に戻しました」
                    # rescue RecordInvalid（item_id :taken）/ RecordNotUnique → alert
end
```

- **リダイレクト**: `shopping_list_items_path(anchor: dom_id(entry))` に `status: :see_other`。
- **警告文言**:
  - 一意制約違反: 「<品名>は未購入リストにすでにあるため、未購入に戻せませんでした」
  - その他の検証エラー（既存データ不整合）: 「<品名>を未購入に戻せませんでした」
- **事前条件**: `params[:shopping_list_item_id]` は整数文字列であること。不正な値は `find` で 404 になる。
- **事後条件**:
  - 成功時は DB の `purchased_at` が目的の状態になっている。
  - 失敗時は DB が変更されていない（`update!` のトランザクションがロールバックするため）。
- **品名の扱い**: flash の文言に入る品名はトースト側の ERB でエスケープされる（XSS なし）。

### ShoppingListItemPresenter（変更）

| メソッド | 戻り値 | 用途 |
|---|---|---|
| `toggle_label` | `String` 例: 「牛乳 購入済み」 | トグルボタンのアクセシブルな名前。状態に依らず一定で、状態は `aria-pressed` で伝える |
| `status_label` | — | 削除する。状態は `aria-pressed` で伝えるため、`sr-only` の状態テキストは不要になる |

### View: `_item.html.erb`（変更）

- `[data-shopping-list-item-status]` の `span` を `button_to` に差し替える。
  - `button_to shopping_list_item_purchase_path(entry.id), method: (entry.purchased? ? :delete : :post)`
  - 属性:
    - `data-testid="shopping-list-item-toggle"`
    - `data-shopping-list-item-status`（契約を維持）
    - `aria-pressed="true|false"`
  - クラス: `inline-flex h-11 w-11 shrink-0 items-center justify-center rounded-full -my-2 -ml-2 hover:bg-surface-container-high active:scale-95 transition` + `focus_ring_class`
  - ボタンの中身:
    - アイコン: 未購入は `radio_button_unchecked`（`text-outline`）、購入済みは `check_circle`（filled、`text-secondary`）。`icon` ヘルパーが `aria-hidden` を付ける。
    - `<span class="sr-only">` に `toggle_label`。
  - フォーム（`form` 要素）は `class: "contents"` にしてレイアウトに影響させない。
- li 側の `data-purchased`・打ち消し線は TICKET-015 のまま。

## Error Handling

| 事象 | 応答 | DB |
|---|---|---|
| id が存在しない | 404（`RecordNotFound`） | 変更なし |
| CSRF トークン不正 | 422（`InvalidAuthenticityToken`） | 変更なし |
| GET でアクセス | 404（ルート未定義） | 変更なし |
| 戻し時に同 Item の未購入が既に存在（検証） | 303 + alert | 変更なし |
| 同上（競合で DB の部分一意インデックス違反） | 303 + alert | ロールバック |
| 二重送信 | 303 + notice | 変更なし |

## Testing Strategy

- **routing**（`test/controllers/shopping_list_items/purchases_controller_test.rb`）
  - POST / DELETE → `shopping_list_items/purchases#create/#destroy`。
  - GET は未定義。既存ルート（index）を維持。
- **request**（同ファイル）
  - 購入済みにする: 303、アンカー、purchased_at、notice トースト、Stock.count 不変。
  - 冪等性: 購入済みへの再送信で purchased_at が変わらない。未購入への再送信でエラーにならない。
  - 未購入に戻す: notice。
  - 一意制約違反: 検証経路と、`RecordNotUnique` をスタブした経路の 2 通り。alert トーストが出て、状態は変わらない。
  - 存在しない id は 404。
  - CSRF: `ActionController::Base.allow_forgery_protection = true` にして、トークン無しの送信が 422 で変更なしになること。
- **presenter**: `toggle_label` を検証し、`status_label` の削除に合わせてテストを更新する。
- **view**（`test/views/shopping_list_items_view_test.rb` を更新）
  - 各項目のボタンの送信先・メソッド（hidden `_method=delete` の有無）。
  - `aria-pressed`、sr-only のトグル名、アイコンの `aria-hidden`、`h-11 w-11`、フォーカスリング。
  - 「操作要素が無い」とする TICKET-015 のテストは、このチケットの要件に合わせて置き換える。
- **token scan**: 既存の `shopping_list_items` スキャンがそのまま対象になる。

### TDD サイクル
ルート → create → destroy（成功）→ 冪等 → 一意制約 → 404 / CSRF → presenter → view の順に、それぞれ Red → Green → Refactor で進める。

## Security Considerations
- CSRF: `protect_from_forgery`（既定）。`button_to` が hidden の `authenticity_token` を出力する。
- 状態変更は POST / DELETE のみ受け付け、GET での状態変更は無い。
- パラメータは id だけを使い、Strong Parameters の対象となる属性入力は無い。
- 認証・認可はアプリ全体で未導入（家庭内の単一ユーザー前提）。導入時はこのコントローラも対象にする。

## Performance & Scalability
- 1 リクエストあたりのクエリ: SELECT 1、検証用 SELECT 1（戻し時）、UPDATE 1。
- 一覧画面のクエリ数は TICKET-015 の一定性テストで引き続き担保する（`button_to` は DB にアクセスしない）。

## Accessibility
- トグルボタンパターン: アクセシブルな名前は一定（「牛乳 購入済み」）、状態は `aria-pressed`。
- タップ領域は 44×44px（WCAG 2.5.5 / 2.5.8）。
- フォーカスリングは `focus-visible`。
- 結果通知はトースト: notice は `role=status` / polite、alert は `role=alert`。
- リダイレクト先のアンカーで、操作した項目へスクロール位置を戻す。
