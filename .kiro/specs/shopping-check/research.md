# Research & Gap Analysis — shopping-check

## Summary
- **規模**: 既存の買い物リスト（TICKET-015）への拡張。モデル操作（`mark_purchased!` / `mark_unpurchased!`）とトースト（TICKET-020）は既に揃っており、不足しているのはルート・状態変更用コントローラ・チェックボタンの view のみ。
- **主な課題**: (1) RESTful なルート設計と routes.rb の最小差分の両立。(2) 未購入の一意制約に違反したときの扱い（検証エラーと DB 例外の 2 経路）。(3) `button_to` でのアクセシブルなトグル表現。
- **推奨**: 購入を「項目に従属する単数リソース `purchase`」とみなし、`POST` で購入済み、`DELETE` で未購入に戻す。専用コントローラ `ShoppingListItems::PurchasesController` を新設する。

## 既存資産の調査

| 領域 | 既存 | ギャップ |
|---|---|---|
| モデル | `ShoppingListItem#mark_purchased!(at:)` / `#mark_unpurchased!` / `#purchased?`。未購入 item_id の一意検証（`validates :item_id, uniqueness: { conditions: purchased_at IS NULL }`）と DB の部分一意インデックス `index_shopping_list_items_on_item_id_unpurchased` | なし。戻し時に `ActiveRecord::RecordInvalid`（通常）と `ActiveRecord::RecordNotUnique`（競合時）が起き得るので、両方を捕捉する必要がある |
| ルート | `resources :shopping_list_items, only: :index, path: "shopping_list"`（1 行） | 状態変更のルートが無い |
| コントローラ | `ShoppingListItemsController#index`。`ApplicationController` は空（`rescue_from` なし） | 状態変更のアクションが無い。404 は Rails 標準の `RecordNotFound` → 404（本番は `public/404.html`、テストは `show_exceptions = :rescuable`） |
| CSRF | `ActionController::Base` の既定（`load_defaults 7.1` で `protect_from_forgery with: :exception`）。レイアウトに `csrf_meta_tags` あり。テスト環境は `allow_forgery_protection = false` | 保護自体は有効。テストで一時的に有効化して検証する必要がある |
| トースト | `redirect_to ..., notice:` / `alert:` → `shared/toasts` が描画（notice: role=status / polite、alert: role=alert） | なし（そのまま利用できる） |
| view | `_item.html.erb` に `[data-shopping-list-item-status]` の差し替え位置、li の id / data 属性（TICKET-015 で用意済み）。`icon` ヘルパー、`focus_ring_class` | ボタン（フォーム）が無い。TICKET-015 の view テストが「main に button / form が無い」を検証しているため、このテストの更新が必要 |
| フォーム | アプリ内に `button_to` の使用例は無い（`form_with` は検索の GET のみ） | `load_defaults 7.1` により `button_to` は `<button type="submit">` を生成し、ブロックで中身を書ける。`method: :delete` は hidden の `_method` を付ける |

## ルーティングの選択肢

| 案 | ルート | 長所 | 短所 |
|---|---|---|---|
| A. 単数ネストリソース `purchase`（推奨） | `resource :purchase, only: %i[create destroy], module: :shopping_list_items` → `POST/DELETE /shopping_list/:shopping_list_item_id/purchase` | 標準 7 アクションのみで REST に沿う（「購入」という事実を作る / 消す）。状態変更を専用コントローラに分離でき、TICKET-017 の `create`（項目追加）と衝突しない | routes.rb は 1 行 → 3 行（ブロック化） |
| B. member アクション | `member { patch :purchase; patch :unpurchase }` | コントローラが 1 つで済む | 非標準アクション名。2 つの動詞ルートで REST から外れる |
| C. 単一トグル | `patch :toggle` | ルート 1 本 | 冪等でない（二重送信で状態が戻る）。要件 1.3 / 2.3 を満たせない |

案 C は二重送信（モバイルの連打・再送）で状態が反転するため不適。案 A と B の差分量は同程度（どちらも既存行のブロック化）。

## 実装アプローチ
- **新規コントローラ（案 A）**: `ShoppingListItems::PurchasesController#create/#destroy`。共通処理（対象の取得・リダイレクト先）は private メソッドにまとめる。
- **既存コントローラ拡張（案 B）**: `ShoppingListItemsController` に 2 アクションを追加する。今後 create（TICKET-017）なども加わると責務が膨らむ。

## 設計フェーズでの確認事項
- 戻せないときのトースト文言と、検証エラー / DB 例外の両経路のテスト方法。DB 例外はモデルの検証を迂回しないと再現できないため、`stub` で `RecordNotUnique` を発生させる。
- トグルのアクセシブルな名前は固定の文言にし（ARIA の toggle button の指針）、状態は `aria-pressed` で伝える。
- リダイレクトは 303 See Other で返す（DELETE 後の GET を保証するため）。アンカーで操作した項目の位置へ戻す。

---

## Design Review（validate-design 結果）

**判定: GO**

### 指摘事項（実装時に対応）
1. **ルートの形がコーディネーターの例と異なる**: 例に挙がっていた member アクション（`PATCH/DELETE .../purchase`）ではなく、単数ネストリソース（`POST/DELETE .../purchase`）にした。URL は同じで、異なるのは購入済みにするときのメソッド（POST）だけ。「購入」を作る操作なので POST が意味に合い、冪等性はコントローラ側のガードで担保する。PR に理由を書く。
2. **`button_to` のフォームがレイアウトを崩す懸念**: `form` 要素がブロック要素として行の配置に影響しないよう、`form: { class: "contents" }` で回避する。view テストでボタン属性を、目視でレイアウトを確認する。
3. **DB 例外経路のテスト**: モデルの検証があるため通常は `RecordNotUnique` に到達しない。`ShoppingListItem#mark_unpurchased!` をスタブして例外を発生させ、rescue の経路を検証する（Minitest の `stub`）。

### 良い点
- 送るメソッドで目的の状態を決める冪等な設計のため、モバイルの二重タップでも状態が反転しない。
- TICKET-015 で用意した DOM 契約（li の id / `data-shopping-list-item-status`）をそのまま使い、アンカーでのスクロール位置復帰にも利用している。

---

## Implementation Validation（validate-impl 結果）

**判定: GO**

| 観点 | 結果 |
|---|---|
| タスク完了 | tasks.md の 12 項目すべて `[x]` |
| 要件トレーサビリティ | Req 1〜5 の全受け入れ基準を、request（14）/ presenter（9）/ view（18）/ トークンスキャン（7）テストで検証 |
| テスト | `bin/rails test`（`zaikoban_test_b`）: 450 runs, 1586 assertions, 0 failures, 0 errors |
| 設計との整合 | `ShoppingListItems::PurchasesController#create/#destroy`、単数ネストリソース `purchase`、`toggle_label`、`button_to` + `aria-pressed` が設計どおり |
| 目視 | demo seed のデータでヘッドレス Chromium（幅 390px）のスクリーンショットを確認。トグルの実寸は 44×44px、aria-pressed は未購入 3 件が false・購入済み 1 件が true。Tab でトグルにフォーカスし、outline が表示されることを確認 |
| スコープ | routes.rb は既存行のブロック化（+2 行）のみ。Stock は参照しない。home / stocks / items は未変更 |

### 設計からの差分（Warning）
- `RecordNotUnique` の経路は、`ShoppingListItem.find` をスタブして例外を発生させる個体を返す方法でテストした（Minitest に any_instance スタブが無いため）。
- 一覧のフォームをそのまま送信するテスト（CSRF 有効・JS なし）を追加した。ボタン → 送信 → 303 の流れを、実際の HTML から再現している。
- TICKET-015 の `ShoppingListItemPresenter#status_label` と `sr-only` の状態テキストは、`aria-pressed` + `toggle_label` に置き換えたため削除した（shopping-list の design.md の記述より新しい）。
