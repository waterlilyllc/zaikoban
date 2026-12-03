# Research & Gap Analysis — shopping-integration

## Summary
- **規模**: 既存の買い物リスト（TICKET-015 / 016）・アイテム詳細（TICKET-008）・ホーム（TICKET-003 / 004）への拡張。モデルの一意制約（同じ Item の未購入は 1 件）とトーストは既にあるため、新しく必要なのは作成エンドポイント、詳細・ホームの操作 UI、「追加済み」の判定の 3 つ。
- **主な課題**:
  1. ホームのカードは `home/_section` がカード全体を `<a>` で包んでいるため、その中にボタンを置くと操作要素が入れ子になる（不正な HTML）。
  2. アイテム詳細の担当は A（TICKET-009 で内訳 partial と presenter を編集中）のため、変更範囲を `_actions` と presenter の必要なフィールドに絞る必要がある。
  3. 「追加済み」の判定で N+1 を出さないこと。
- **推奨**:
  - `ShoppingListItemsController#create` を追加する（`only: %i[index create]`）。
  - 判定用に、複数の品目をまとめて調べられるクラスメソッドを `ShoppingListItem` に追加する。
  - ホームは `home/_section` に「カードの外に置く操作」の任意の差し込み口を追加する。

## 既存資産の調査

| 領域 | 既存 | ギャップ |
|---|---|---|
| ルート | `resources :shopping_list_items, only: :index, path: "shopping_list" do … end` | `create` が無い（`only:` に追加するだけでよい） |
| モデル | `ShoppingListItem`（`belongs_to :item, optional`、名前を item から補完する `fill_name_from_item`、未購入 item_id の一意検証と DB の部分一意インデックス）。`Item has_many :shopping_list_items` | 複数品目の「未購入あり」をまとめて調べるメソッドが無い |
| コントローラ | `ShoppingListItems::PurchasesController` に、303 リダイレクト + flash と、`RecordInvalid` / `RecordNotUnique` の扱いの前例がある | 作成アクションが無い |
| アイテム詳細 | `items/_actions`: 3 つの非活性ボタン（`type=button`、`aria-disabled`、`data-item-action`、`data-item-id`）と注記「操作は準備中です」。`ItemDetailPresenter`（DB 非アクセス）、`ItemsController#show` は `includes` で在庫を事前読み込みする | 買い物の状態を表すフィールドが無い。既存テストは「3 つとも非活性」「form / a が 0」を検証しているため、更新が必要 |
| ホーム | `HomeDashboard::RestockItem = Data.define(:id, :name, :quantity, :threshold, :unit)`。`DemoSource` は id: nil。`home/_section` が `<li><a>カード</a></li>` を描画する。カードのリンク先は `item_or_stocks_path` | 買い物の状態フィールドが無い。カードの外に操作を置く仕組みが無い |
| リダイレクト | Rails 7.1 の `redirect_back_or_to`（Referer が別ホストなら既定で fallback する。`allow_other_host` は false） | なし |
| トークンスキャン | `home` / `items` / `shopping_list_items` の view を走査済み | なし（既存のスキャンでそのまま検査される） |

## 選択肢

### A. アイテム詳細の「追加済み」判定
| 案 | 内容 | 評価 |
|---|---|---|
| A1（推奨） | `ItemsController#show` で判定し（EXISTS 1 クエリ）、`ItemDetailPresenter.new(..., in_shopping_list:)` に渡す | presenter は DB 非アクセスのまま。在庫件数に依らない |
| A2 | presenter が遅延で問い合わせる | presenter の「DB 非アクセス」方針に反する |
| A3 | `includes(:shopping_list_items)` | 購入済みの履歴も含めて全件を読み込むため、件数が増えると重くなる |

### B. ホームのカードの外に操作を置く方法
| 案 | 内容 | 評価 |
|---|---|---|
| B1（推奨） | `home/_section` に任意の local `item_actions`（item → HTML または nil を返す Proc）を追加し、`<li>` 内のリンクの後ろに描画する | 他のセクションには影響しない（指定しなければ従来どおり）。差分は数行 |
| B2 | 補充カードだけ `_section` を使わずに描画する | 重複が増え、差分も大きい |
| B3 | カード（`<a>`）の中にボタンを置く | 操作要素が入れ子になり、不正な HTML（a11y 上も問題） |

### C. 複数品目の判定（将来のホーム実データ用）
- `ShoppingListItem.unpurchased_item_ids(item_ids)` → `Set<Integer>`（`WHERE purchased_at IS NULL AND item_id IN (…)` の 1 クエリ）。詳細画面でも同じメソッドを使えば判定のルールが 1 か所にまとまる。

## 設計フェーズでの確認事項
- 作成時の入力はトップレベルの `item_id` / `quantity` とする（`button_to ..., params: { item_id: }`）。品目が無ければ `ParameterMissing` → 400。
- 数量が不正なときは `RecordInvalid`（quantity）として警告トーストを出す。一意制約違反（`item_id :taken`）のときは「すでにあります」の通知にする。
- 戻り先は `redirect_back_or_to shopping_list_items_path, status: :see_other` とする。

---

## Design Review（validate-design 結果）

**判定: GO**

### 指摘事項（実装時に対応）
1. **担当範囲の外にあるファイルへの変更**:
   - `items/show.html.erb`（render 行 1 行）と `ItemsController#show`（presenter に判定を渡す 1 行）は、コーディネーターが示した範囲（`_actions` と presenter）の外にある。判定をコントローラで行う設計（presenter を DB 非アクセスに保つ）に必要な最小差分として、PR で明示する。
   - `home/_section` への任意の local 追加も同様で、カードの `<a>` の中にボタンを置かない（不正な HTML を避ける）ために必要。
2. **既存テストの更新**: `items_controller_test` の「3 つとも非活性・form / a が 0」は本チケットの要件と矛盾するため、「使う / 補充は非活性、買い物は有効」に置き換える。A の TICKET-009 とコンフリクトしうるため、変更はこのテストケースだけに限定する。
3. **`redirect_back_or_to` のテスト**: Referer ヘッダーの有無と、別ホストの Referer の 3 通りを request テストで固定する。

### 良い点
- 「未購入があるか」の判定を `ShoppingListItem.unpurchased_item_ids` 1 か所にまとめ、詳細画面と将来のホーム実データで同じルールと同じクエリ形を使う。
- モデルの検証と DB の一意制約の両方を「すでにある」として扱うため、二重送信や競合でも冪等になる。

---

## Implementation Validation（validate-impl 結果）

**判定: GO**

| 観点 | 結果 |
|---|---|
| タスク完了 | tasks.md の 13 項目すべて `[x]` |
| 要件トレーサビリティ | Req 1〜6 の全受け入れ基準を、次のテストで検証した: model（2）、追加エンドポイント（13）、アイテム詳細（7 + 既存 1 件の更新）、presenter（2）、ホーム（5）、値オブジェクト（3）、トークンスキャン（home / items） |
| テスト | `bin/rails test`（`zaikoban_test_b`、最新の master に rebase した後）: 694 runs, 2403 assertions, 0 failures, 0 errors |
| 設計との整合 | `ShoppingListItemsController#create`、`ShoppingListItem.unpurchased_item_ids`、`ItemDetailPresenter#in_shopping_list?`、`RestockItem#in_shopping_list`、`home/_section` の `item_actions`、`home/_restock_action` が設計どおり |
| 目視 | demo seed のデータで、ヘッドレス Chromium（幅 390px）で詳細の「買い物に追加」/「買い物リストに追加済み」と、ホームの補充カード（未追加・追加済み・デモ品）を確認した。実寸は詳細 114×72 / 114×94、ホーム 144×44 / 118×44（いずれも高さ 44px 以上） |
| スコープ | routes.rb は `only:` の 1 か所だけ。アイテム詳細は `_actions` と presenter のフィールド追加に加え、`show.html.erb` の render 1 行、`ItemsController#show` の 1 行。ホームは補充カードと `_section` の任意の local。`HomeDashboard` 本体と `DemoSource` は未変更 |

### 設計からの差分（Warning）
- ホームの操作は、右下の FAB と重ならないよう左寄せにした（設計では右寄せ）。
- rebase の際、TICKET-009 の `items/show.html.erb`（内訳の render 行）とコンフリクトしたため、内訳は master の行、アクションは本チケットの行で解消した。
- 既存の TICKET-008 テスト「3 つとも非活性」は、「使う / 補充は非活性、買い物は存在する」に置き換えた。買い物側の詳細は `items_shopping_test.rb` で検証している。
