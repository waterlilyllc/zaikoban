# Design Document — empty-states

## Overview
**Purpose**: すべての空状態を共通の `shared/_empty_state` で描画し、「なぜ空か」と「次の行動」を伝える。空の DB でも、全画面が破綻せずに表示されることをテストで保証する。

**Non-Goals**:
- ホームの presenter・データソース（B さんの #54）
- 追加フォームの view・カードの画像（C さんの TICKET-012）
- 新しい画面の追加

## Components & Interface Contracts

### shared/_empty_state

| local | 型 | 必須 | 説明 |
|---|---|---|---|
| `testid` | String | ○ | ルート要素の data-testid（既存の契約を保つ） |
| `icon` | String | ○ | Material Symbols の名前（`icon` ヘルパ、aria-hidden） |
| `title` | String | ○ | 状態を表す 1 文（`<p>`、太字） |
| `description` | String | - | 補足・次の行動の説明 |
| `action` | Hash `{ label:, path:, icon: nil, testid: nil }` | - | 操作リンク（`min-h-11`、`focus_ring_class`） |
| `compact` | Boolean | - | 既定 false。true ならセクション内用の小さい表示 |

- ルートは `<div>` にする（見出しは呼び出し側の構造に任せる）。タイトルを `<p>` にすることで、h1 → h2 の階層を壊さない。
- 文言は ERB でエスケープする。

### 各画面の使い方

| 画面 | testid | icon | title | description | action |
|---|---|---|---|---|---|
| /stocks 備蓄なし | stock-list-empty | inventory_2 | まだ備蓄がありません | 最初の備蓄を登録して、期限や残りを管理しましょう | 備蓄を追加する → /stocks/new |
| /stocks 検索 0 | stock-list-no-results | search_off | 「q」に一致する備蓄はありません | 別のことばで探すか、検索をクリアしてください | 検索をクリア → /stocks |
| /stocks 絞り込み 0 | 同上 | filter_alt_off | 「条件」に一致する備蓄はありません | ほかの在庫は絞り込みを解除すると表示されます | 絞り込みを解除 → /stocks |
| /stocks 両方 0 | 同上 | search_off | 「q」に一致する備蓄はありません | 「条件」で絞り込み中です。検索と絞り込みを解除すると、すべての備蓄を表示します | 検索と絞り込みを解除 → /stocks |
| /shopping_list 両方空 | shopping-list-guide | shopping_cart | 買い物リストは空です | 品目の詳細画面の「買い物に追加」や、ホームの「補充が必要なもの」から追加できます | 備蓄一覧を見る → /stocks |
| /shopping_list 各セクション | shopping-list-<key>-empty（compact） | 未購入: remove_shopping_cart / 購入済み: history | 既存の文言 | - | - |
| /items/:id 在庫なし | item-breakdown-empty（compact） | inventory_2 | 在庫はありません | 買ってきたら在庫を登録しましょう | 在庫を追加する → /stocks/new?name=品名 |
| ホーム各セクション | section-empty（compact） | セクションごと | 「<セクション名>はありません」 | - | - |
| ホーム初回 | home-first-run | inventory_2 | 最初の備蓄を登録しましょう | 登録すると、期限が近いものや補充が必要なものがここに表示されます | 備蓄を追加する → /stocks/new |

- `/shopping_list` の両方空の案内は、2 つのセクションの前に置く（セクションの見出しと各空状態は残す）。
- ホームの初回判定（view）: `summary.in_stock_count.zero? && [expiring, restock, unstored].all?(&:empty?)`。初回案内は summary の直後に置く。
- `_breakdown` に任意の local `empty_action` を追加する。`items/show` から `{ label: "在庫を追加する", path: new_stock_path(name: @detail.name) }` を渡す。
- `stocks/_empty_state` と `stocks/_no_results` は、`shared/_empty_state` を呼ぶ薄い partial として残す。`index` の分岐はそのままにする。`_no_results` は locals（query / filter_label）から文言を組み立てる。

### StocksController#new
- `@registration = StockRegistration.new(name: params[:name].presence)`。`name` 以外のパラメータは受け取らない。

## Error Handling / Security
- `name` パラメータは、フォームの初期値としてエスケープされて出力される。検証は送信時の `StockRegistration` が行う（長すぎれば送信時にエラー）。
- 空の DB での表示: ホーム（DemoSource は固定データなので、空のソースは stub で確認する）、/stocks、/shopping_list、/stocks/new が 200 になることをテストする。

## Non-Functional Requirements
- **アクセシビリティ**:
  - アイコンは aria-hidden で、状態はテキストで伝える。
  - 操作は 44px 以上で、フォーカスリングを付ける。
  - 見出しの階層は各画面のまま。
- **デザイン**:
  - 通常: `bg-surface-container-lowest rounded-2xl p-8`
  - compact: `rounded-xl bg-surface-container-low p-4`
  - トークンのみを使う（shared のスキャン対象）。

## Testing Strategy
- **View `test/views/empty_state_test.rb`**: 必須項目、description・action の有無、compact、エスケープ、44px・フォーカスリング、アイコンの aria-hidden
- **Request `test/controllers/empty_states_test.rb`**（空の DB: setup で全テーブルを削除）:
  - /stocks（備蓄なし・検索・絞り込み・両方）
  - /shopping_list（両方空・片方空）
  - /items/:id（在庫なし → name 付きリンク）
  - /stocks/new?name=
  - ホーム（各セクション空・初回 / 初回でない）
  - 全画面 200
- 既存テストの文言を更新する。
