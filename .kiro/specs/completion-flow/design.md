# Technical Design — completion-flow

## Overview
状態を変える操作のあとの遷移・通知・次の操作の規則（ルールセット）を定め、次の 4 点で揃える。

- 唯一 302 だった在庫の追加を 303 にする。
- 在庫の追加後の品目詳細に完了バナーを出す。「続けて追加」は場所・箱を入力済みの追加フォームへ、「一覧へ」は備蓄一覧へ。
- 4 画面の戻るリンクを、安全に検証した戻り先と行き先のラベルで揃える。
- テストの重複宣言を削除する。

**Users**: 在庫番の利用者（モバイル、JS 無しでも動くこと）。
**Impact**:
- 新規:
  - `BackLink`（presenter）
  - `BackLinkHelper`
  - `RegistrationFollowUp`（presenter）
  - `items/_follow_up` partial
- 変更:
  - `StocksController#new` / `#create`
  - `ItemsController#show`
  - 4 画面のヘッダーの戻るリンク
  - `items/show` の main 要素（フォーカスの移動先）

### Goals
- 操作後の遷移規則を 1 つの表で定義し、テストで全操作を確認する。
- 戻るリンクの戻り先は、同一ホストかつルートに一致する許可済みの画面に限る（オープンリダイレクトにしない）。
- 連続登録を 1 タップで続けられる（場所・箱を引き継ぐ）。

### Non-Goals
- 操作元の経路を、品目詳細の操作後や 422 の再表示後まで保つこと（return_to をリンクやフォームに埋め込む）。research.md の「制約・リスク」を参照。
- 追加フォームのマークアップの変更（C の TICKET-012）、空状態（A の TICKET-018）。
- トーストの仕組み自体の変更。

## 遷移規則（ルールセット）

| 操作 | 成功時の遷移 | 状態 | 通知 | 次の操作 |
|---|---|---|---|---|
| POST /stocks | 登録した品目の詳細 | 303 | notice「〇〇を登録しました（新しい場所…）」 | 完了バナー: 「続けて追加」（/stocks/new?location_name=…&box_name=…）・「一覧へ」（/stocks） |
| POST /stocks（入力不正） | 遷移しない（フォームを再表示） | 422 | フォームのエラー概要（role=alert） | 各欄の修正 |
| POST /stocks/:id/consumption | 操作元。分からなければ品目詳細 | 303 | notice / alert（StockAdjustmentMessage） | 操作元の画面で続けて操作 |
| POST /stocks/:id/replenishment | 同上 | 303 | 同上 | 同上 |
| POST /shopping_list | 操作元。分からなければ買い物リスト | 303 | notice（追加 / すでにある）/ alert | 追加済みの表示が「買い物リストへ」のリンクになる（TICKET-017） |
| POST・DELETE /shopping_list/:id/purchase | 買い物リスト#該当項目 | 303 | notice / alert | 同じ項目で切り替えを戻せる |

- 「操作元」には `redirect_back_or_to` を使い、他のホストは既定の遷移先へ回す。使う・補充は `allow_other_host: false` を明示している。買い物リストへの追加は `load_defaults 7.1` の `raise_on_open_redirects` で同じ扱いになる。
- 404（存在しない id）は従来どおり。

## 戻る導線

| 画面 | 認める戻り先（`from:`） | 既定 |
|---|---|---|
| /stocks | なし | ホーム |
| /stocks/new | ホーム・備蓄一覧・品目詳細 | 備蓄一覧 |
| /items/:id | ホーム・備蓄一覧・買い物リスト | 備蓄一覧 |
| /shopping_list | なし | ホーム |

ラベルは行き先で決める。

| 行き先 | ラベル |
|---|---|
| home#index | ホームへ戻る |
| stocks#index | 備蓄一覧へ戻る |
| shopping_list_items#index | 買い物リストへ戻る |
| items#show | 品目の詳細へ戻る |

## Architecture

```mermaid
flowchart LR
  subgraph View
    H[各画面のヘッダー] -->|back_link default: from:| BLH[BackLinkHelper]
    IS[items/show] --> FU[items/_follow_up]
  end
  BLH -->|return_to / Referer / base_url / path| BL[BackLink.resolve]
  BL -->|recognize_path GET| RT[(Rails routes)]
  SC[StocksController#create] -->|flash stock_registered: 場所名・箱名| IC[ItemsController#show]
  IC -->|RegistrationFollowUp.from_flash| FU
  FU -->|new_stock_path prefill| SN[StocksController#new]
  SN -->|StockRegistration.new location_name box_name| F[既存のフォーム]
```

## Components and Interfaces

### BackLink（`app/presenters/back_link.rb`）
```ruby
class BackLink < Data.define(:path, :label)
  LABELS = { "home#index" => "ホームへ戻る", "stocks#index" => "備蓄一覧へ戻る",
             "shopping_list_items#index" => "買い物リストへ戻る", "items#show" => "品目の詳細へ戻る" }.freeze
  MAX_LENGTH = 2048

  # @param default      [String] 既定の戻り先（アプリ内のパス。LABELS のいずれかの画面）
  # @param allowed      [Array<String>] 認める戻り先の "controller#action"
  # @param return_to    [Object] params[:return_to]（String 以外は無視）
  # @param referer      [String, nil] request.referer
  # @param base_url     [String] request.base_url（同一ホストの判定）
  # @param current_path [String] request.path（自画面の除外）
  # @return [BackLink]
  def self.resolve(default:, allowed:, return_to: nil, referer: nil, base_url:, current_path:); end
end
```

**候補の検証**（return_to → Referer の順で、最初に通ったものを使う）:
1. String であり、長さが MAX_LENGTH 以下で、制御文字・バックスラッシュを含まない。
2. return_to の場合: 「/」で始まり「//」で始まらない相対パスで、`URI` で解釈でき、scheme と host を持たない。
3. Referer の場合: `URI` で解釈でき、scheme・host・port が `base_url` と一致する。
4. `path`（+ `?query`、fragment は捨てる）を `Rails.application.routes.recognize_path(path, method: :get)` で解釈できる（`ActionController::RoutingError` なら不採用）。
5. `"#{controller}##{action}"` が `allowed` に含まれる。
6. path が `current_path` と異なる。

どれも通らなければ `default`（ラベルは既定の行き先から決める）を使う。

### BackLinkHelper（`app/helpers/back_link_helper.rb`）
```ruby
# @return [BackLink]
def back_link(default:, from: [])
```
`params[:return_to]`、`request.referer`、`request.base_url`、`request.path` を `BackLink.resolve` に渡す。

### 戻るリンクのマークアップ（4 画面のヘッダー）
- `link_to back.path, aria: { label: back.label }, data: { testid: "back-link" }`。
- 既存の見た目のクラスに加えて `focus_ring_class` を付ける（備蓄一覧に無かったため）。

### RegistrationFollowUp（`app/presenters/registration_follow_up.rb`）
```ruby
class RegistrationFollowUp < Data.define(:location_name, :box_name)
  # @param value [Object] flash[:stock_registered]（Hash 以外・nil なら nil を返す）
  # @return [RegistrationFollowUp, nil]
  def self.from_flash(value); end
  # @return [Hash{Symbol=>String}] 追加フォームの入力済みの値（空は除く）
  def prefill; end
  # @return [String, nil] "冷蔵庫 / 防災ボックス" のような引き継ぐ場所の表示（無ければ nil）
  def place_label; end
end
```

### StocksController
- `#new`: `StockRegistration.new(prefill_params)` を使う。`prefill_params` は `params.slice(*PREFILL_KEYS).permit(*PREFILL_KEYS)`（`PREFILL_KEYS` は name・location_name・box_name。name は TICKET-018 が先に追加したもの）で、スカラー以外は落ちる。
- `#create`（成功）: 次のように 303 でリダイレクトする。
  ```ruby
  redirect_to item_path(item), status: :see_other, notice: …,
              flash: { stock_registered: { "location_name" => stock.location&.name, "box_name" => stock.box&.name }.compact }
  ```
  場所は `Stock#fill_location_from_box` で箱から補われる。

### ItemsController#show
- `@follow_up = RegistrationFollowUp.from_flash(flash[:stock_registered])` を設定する。

### items/_follow_up（完了バナー）
- 品目詳細の本文の先頭に置き、`<section aria-labelledby>` の見出しは「続けて操作」にする。live region にはしない（登録結果の読み上げはトーストが担う）。
- 「続けて追加」（`new_stock_path(follow_up.prefill)`）と「一覧へ」（`stocks_path`）を置く。どちらも `min-h-11`、`focus_ring_class`、装飾アイコンで作る。
- 場所を引き継ぐときは「場所: 冷蔵庫 / 防災ボックス」を補足として表示する。
- 閉じるボタンは `hidden` で出力する。インラインの nonce スクリプトがボタンを表示してクリックを結び付け、閉じたら `main`（`tabindex="-1"`）へフォーカスを移す。JS が無効ならボタンは表示されない。

## Error Handling / Security
- **オープンリダイレクト**: 戻るリンクはリダイレクトではなく href だが、他のホスト・`//evil` ・`javascript:` を拒否する（上記 1〜3）。リダイレクト側は従来どおり `redirect_back_or_to` で他のホストを拒否する。
- **flash の値**: セッションの Cookie を経由する。String 以外の値や想定外のキーは `from_flash` が捨てる。
- **prefill のクエリ**: 場所名・箱名だけを受け付け、値はフォームの既存の検証（最大長・正規化）に任せる。表示は ERB でエスケープする。

## Testing Strategy
1. **unit**:
   - `test/presenters/back_link_test.rb`: 各候補の採用と拒否。他のホスト、別ポート、`//`、`javascript:`、`\`、制御文字、長すぎる値、ルートに無いパス、許可していない画面、自画面、return_to の優先、ラベル、query の保持、fragment の除去を確かめる。
   - `test/presenters/registration_follow_up_test.rb`
2. **request**:
   - `test/integration/completion_flow_test.rb`: ルールセットの表の各行（状態・遷移先・トースト）。
   - 完了バナー: 登録直後だけ表示し、再読み込みでは消えること。リンク先と入力済みの値、閉じるボタンが `hidden` で出力されること、アクセシビリティの属性。
   - 追加フォームの入力済みの値（許可したキーのみ、配列は無視）。
   - 4 画面の戻るリンク（Referer と既定、ラベル、他ホストの Referer）。
3. **既存テストの更新**: `stocks_controller_test`（ラベル「戻る」→「ホームへ戻る」）、`stocks_new_test` の 302 前提（`assert_redirected_to` は 303 でも通る）。`shopping_list_items_create_test` の `fixtures :all` を削除する。

## Performance
- `recognize_path` はメモリ上の処理で、DB は使わない。完了バナーも flash を読むだけなので、追加のクエリは無い（既存のクエリ数一定のテストを維持する）。
