# Technical Design — add-form

## Overview
- **Purpose**: 備蓄 1 件（品目名・量・単位・期限・場所・箱）を登録するフォームと、その登録処理を提供する。
- **Impact**:
  - 新設
    - `app/forms/stock_registration.rb`
    - `app/views/stocks/_form.html.erb`
    - `_form_header.html.erb`
    - `_form_errors.html.erb`
  - 変更
    - `config/routes.rb`（stocks の 1 行に `create` を追加）
    - `StocksController#new` / `#create`
    - `stocks/new.html.erb`
  - 削除
    - `stocks/_placeholder.html.erb`（使われなくなるため）
    - プレースホルダのテスト

### Non-Goals
- 候補表示や新しい場所の追加（TICKET-013）
- 写真（TICKET-012）
- 登録完了後の導線の作り込み（TICKET-014）
- カテゴリと補充目安の入力
- i18n の導入

## Architecture
```mermaid
sequenceDiagram
    participant U as User
    participant C as StocksController
    participant F as StockRegistration
    participant DB as Item and Stock
    U->>C: GET /stocks/new
    C-->>U: form
    U->>C: POST /stocks (stock params)
    C->>F: new(params).save
    F->>F: validate
    F->>DB: transaction find_or_create Item, create Stock
    alt success
        C-->>U: 302 item_path(item) notice
    else invalid
        C-->>U: 422 form with errors
    end
```

## Components and Interfaces

### StockRegistration（`app/forms/stock_registration.rb`）
```ruby
class StockRegistration
  include ActiveModel::Model
  include ActiveModel::Attributes

  NAME_MAX = 100; UNIT_MAX = 10; QUANTITY_LIMIT = 100_000_000

  attribute :name, :string
  attribute :quantity, :string
  attribute :unit, :string
  attribute :expires_on, :string
  attribute :location_id, :string
  attribute :box_id, :string

  def self.model_name = ActiveModel::Name.new(self, nil, "Stock")

  attr_reader :item, :stock          # 保存後に参照できる
  def normalized_name   -> String    # 前後の空白（全角を含む）を除去
  def quantity_value    -> BigDecimal | nil
  def expires_on_value  -> Date | nil
  def save              -> Boolean   # valid? でなければ false。トランザクションで登録する
  def persisted? = false
end
```
- 検証（メッセージは日本語の文をそのまま持つ）:

| 項目 | 条件 | メッセージ |
|------|------|-----------|
| name | 空 | 名前を入力してください |
| name | 100 文字を超える | 名前は100文字以内で入力してください |
| quantity | 空 | 量を入力してください |
| quantity | 数値でない | 量は数字で入力してください |
| quantity | 負 | 量は0以上で入力してください |
| quantity | 1 億以上 | 量が大きすぎます |
| quantity | 小数第 3 位以下を含む | 量は小数第2位までで入力してください |
| unit | 10 文字を超える | 単位は10文字以内で入力してください |
| expires_on | 日付として解釈できない | 期限は正しい日付で入力してください |
| location_id | 存在しない | 場所が見つかりません |
| box_id | 存在しない | 箱が見つかりません |
| box_id | 場所と一致しない | 箱は選んだ場所にあるものを選んでください |

- save の流れ:
  1. `return false unless valid?`
  2. `transaction` の中で次を行う。
     - `@item = find_or_create_item`
     - `@stock = @item.stocks.create!(…)`
  3. `true` を返す。
  4. `ActiveRecord::RecordInvalid` が起きた場合は、エラーを写して `false` を返す（トランザクションはロールバックされる）。
- `find_or_create_item`:
  - `Item.find_by(name:)` で探す。
    - 見つかった場合: 単位が空で入力があれば補完する。
    - 見つからない場合: `Item.create!(name:, unit:)` で作成する。
  - 作成時に `RecordNotUnique` が起きたら、1 回だけ再試行する。

### StocksController
```ruby
def new
  @registration = StockRegistration.new
  load_form_options
end

def create
  @registration = StockRegistration.new(registration_params)
  if @registration.save
    redirect_to item_path(@registration.item), notice: "#{@registration.item.name}を登録しました"
  else
    load_form_options
    render :new, status: :unprocessable_entity
  end
end

private
def registration_params = params.require(:stock).permit(:name, :quantity, :unit, :expires_on, :location_id, :box_id)
def load_form_options
  @locations = Location.ordered
  @boxes = Box.includes(:location).ordered
end
```
- `params[:stock]` が無い場合（`ParameterMissing`）は Rails 標準の 400 にする。

### View
- `new.html.erb`:
  - `content_for :title, "備蓄を追加 - 在庫番"`
  - ルート `div[data-testid=stock-new]` の中に `_form_header`（戻るリンク、h1「備蓄を追加」）と `_form` を置く。
- `_form_errors`:
  - locals: `registration`
  - `div[role=alert][data-testid=stock-form-errors][tabindex=-1]` の中に、見出し「入力内容を確認してください」と、各エラーの `a[href=#stock_<attr>]` を並べる。
- `_form`:
  - `form_with model: registration, url: stocks_path, data-testid=stock-form`
  - 入力欄（`label` + `input`）:
    - 名前: `text`、`autocomplete=off`、`maxlength=100`
    - 量: `text` + `inputmode=decimal`
    - 単位: `text` + 補足文
    - 期限: `date`
    - 場所: `select`。先頭に「未設定」
    - 箱: `select`。optgroup に場所名を使う
  - エラーのある欄:
    - `aria-invalid=true`
    - `aria-describedby=stock_<attr>_error`
    - `p#stock_<attr>_error.text-error` にメッセージを出す
  - 補足文は `aria-describedby` に併記する。
  - 写真と場所の追加の slot を置く。
  - 送信ボタン `button[type=submit]`「登録する」
- 入力欄の見た目は 1 つのヘルパーメソッド（`StocksHelper#stock_field_classes(invalid)`）にまとめる。

## Error Handling
| ケース | 対応 |
|--------|------|
| 検証エラー | 422 で再表示し、エラー概要と項目ごとのエラーを出す |
| Stock の検証失敗（モデル側） | エラーを写して 422。Item の作成はロールバックする |
| 同時登録で品目名が重複する | 1 回だけ再検索する |
| `stock` パラメータが無い | 400 |
| 想定外の属性 | Strong Parameters で除外する |

## Testing Strategy
- **Unit `stock_registration_test`**:
  - 各検証の境界（名前 100 / 101 文字、全角スペースだけの名前、量 0 / -0.01 / 1e8 / 99999999.99 / 1.005 / "abc"、単位 10 / 11 文字、期限が不正 / 空、存在しない ID、箱と場所の不一致、箱だけを指定したときの場所の補完）
  - 正規化した名前で既存の Item を再利用すること
  - 単位の補完と非上書き
  - 新しい Item の単位
  - ロールバック（Stock の失敗で Item が残らないこと）
  - RecordNotUnique 時の再試行
  - model_name / param_key
- **Integration `stocks_new_test`**:
  - 表示: label の対応、inputmode、type=date、select の選択肢と optgroup、slot、CSRF、title、戻るリンク
  - 成功時: リダイレクト、notice、件数の増加
  - 失敗時: 422、role=alert、aria-invalid / aria-describedby、入力値の保持、件数が変わらないこと
  - Strong Parameters
- **Static**: stocks のトークン検査に新しい view が含まれることを確認する（`app/views/stocks/*.erb` は既に対象）。

## Security / A11y / Performance
- **Security**:
  - CSRF は Rails 標準。
  - Strong Parameters を使う。
  - 出力は ERB でエスケープし、エラーメッセージに利用者の入力値を含めない。
- **A11y**:
  - すべての入力欄に label を付ける。
  - エラー概要は `role=alert` とし、各欄へのリンクを付ける。
  - `aria-invalid` / `aria-describedby` を付ける。
  - ボタンに type を指定する。
  - アイコンは aria-hidden にする。
- **Performance**: フォームの表示は locations と boxes（+ location）の固定数のクエリで済ませる。
