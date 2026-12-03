# Technical Design — location-box-ux

## Overview
- **Purpose**: 追加フォームの場所と箱を、候補付きのテキスト入力にする。存在しない名前が入力されたら、その場所・箱を作成する。
- **Impact**:
  - `StockRegistration`: 属性を変更し、場所・箱の解決と作成を追加し、量を正規化する
  - `StocksController#create`: Strong Parameters と notice を変更する
  - `stocks/_form`: datalist と切り替えスクリプトを追加する
  - routes の変更は無い
- **Non-Goals**:
  - 場所・箱の編集・削除・統合
  - アイコンの選択
  - 最近使った場所のチップ
  - i18n

## Components and Interfaces

### StockRegistration（変更）
```ruby
attribute :location_name, :string   # location_id を置き換え
attribute :box_name, :string        # box_id を置き換え
PLACE_NAME_MAX = 50

attr_reader :location, :box          # 保存後に参照できる
def created_location? / created_box? -> Boolean
def quantity_value                   # NFKC で正規化してから BigDecimal に変換
```
- **検証**:

| 条件 | 項目 | メッセージ |
|------|------|-----------|
| 場所名が 50 文字を超える | location_name | 場所は50文字以内で入力してください |
| 箱名が 50 文字を超える | box_name | 箱は50文字以内で入力してください |
| 箱名だけが入力され、一致する箱が 0 件 | box_name | 新しい箱を作るときは場所も入力してください |
| 箱名だけが入力され、一致する箱が複数 | box_name | 同じ名前の箱が複数の場所にあります。場所も入力してください |

- **保存（トランザクション内）**:
  1. 場所名がある場合: `find_or_create_with_retry(Location, name:)`
  2. 箱名がある場合:
     - 場所がある場合: `find_or_create_with_retry(Box, location:, name:)`
     - 場所が無い場合: 一致する唯一の箱（検証済み）を使う
  3. 品目を find-or-create する（既存の処理）
  4. `stocks.create!(quantity:, expires_on:, location:, box:)`。箱の場所はモデルで補完される
- **`find_or_create_with_retry(model, **attrs)`**:
  - `model.find_by(attrs)` で探し、無ければ `model.create!(attrs)` で作成する。
  - 作成時に `RecordNotUnique` が起きたら、1 回だけ `find_by!` で探し直す。
  - 作成したかどうかを記録する。
- **エラーの写し先**: モデル側の検証エラーは、location → `:location_name`、box → `:box_name` に写す。

### StocksController
- Strong Parameters: `:name, :quantity, :unit, :expires_on, :location_name, :box_name`
- notice: `"#{item.name}を登録しました"` の後に、新しく作ったものがあれば「（新しい場所「X」・箱「Y」を追加）」を付ける。文言はフォームオブジェクトの `created_summary` が返す。

### View `_form`
- **場所**:
  - `f.text_field :location_name`。属性は `list="stock-location-options"`、`autocomplete=off`、`maxlength=50`、`aria-describedby="stock_location_name_hint"`。
  - `datalist#stock-location-options` に、場所の名前を `option value` として並べる。
  - 補足文: 「候補から選ぶか、新しい名前を入力すると追加されます」
- **箱**:
  - `f.text_field :box_name`。属性は `list="stock-box-options"`、`data-box-input`、`aria-describedby="stock_box_name_hint"`。
  - `datalist#stock-box-options` には、`option value=箱名` を並べ、表示は「場所 / 箱」とする。
  - 場所ごとに `datalist#stock-box-options-<location.id>[data-location-name=…]` を出力する。
  - 補足文: 「場所を入力すると、その場所の箱が候補になります。新しい名前は場所に追加されます」
- **スクリプト**: `javascript_tag nonce: true`
  - 対象は `[data-location-input]` と `[data-box-input]`。
  - 場所の入力値を trim し、`datalist[data-location-name]` の中から名前が一致するものを探す。
  - 見つかれば、箱の入力欄の `list` をその datalist の id にする。見つからなければ全件の datalist に戻す。
  - 初期表示時（422 で再表示した場合を含む）にも一度実行する。
- 写真の差し込み口（`data-slot=photo`）は維持する。場所の差し込み口（`data-slot=new-location`）は、このチケットで実装したので削除する。

## Testing Strategy
- **Unit（`StockRegistration`）**:
  - 量の NFKC 正規化（「２．５」「－１」「１２」）
  - 場所・箱の長さの境界（50 / 51 文字）
  - 既存の場所の再利用（正規化した名前で探す）、新しい場所の作成
  - 場所の中での箱の再利用と作成（同じ名前の箱が別の場所にある場合）
  - 箱名だけの入力（一致が 1 件 / 0 件 / 複数）
  - ロールバック（在庫の失敗で場所・箱も残らない）
  - 一意制約違反時の再試行（場所・箱）
  - `created_summary`
- **Request**:
  - 入力欄の label、`list` 属性、datalist の内容と順序、「場所 / 箱」の表示、場所ごとの datalist と data 属性、補足文の `aria-describedby`、スクリプトの nonce と data 属性の契約
  - 新しい場所・箱で登録したときの notice、既存の場所・箱で登録したとき
  - 422 のときの値の保持と aria
  - 表示時のクエリ数が一定であること
- **Static**: トークン検査

## Security / A11y / Performance
- **Security**:
  - Strong Parameters を使う。
  - 名前はモデル側で正規化・一意化される。
  - 出力はエスケープする。datalist の値も同様。
  - スクリプトは nonce 付き。
- **A11y**:
  - label と補足文を付ける。
  - datalist はネイティブのコンボボックスとして支援技術に伝わる。
  - スクリプトは `list` を差し替えるだけで、フォーカスや読み上げを妨げない。
- **Performance**: 表示に必要なクエリは場所（1 本）と箱 + 場所（includes）の固定数。
