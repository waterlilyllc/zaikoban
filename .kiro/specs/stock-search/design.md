# Technical Design — stock-search

## Overview
**Purpose**: 備蓄一覧を実データで表示し、品名でのサーバーサイド GET 検索と、検索状態の UI（入力値の保持・件数・クリア・0 件の空状態）を提供する。
**Impact**:
- 新設: `app/queries/stock_search.rb`、`app/presenters/location_label.rb`
- 変更: `StocksController#index`、`stocks/index`・`_search_bar`
- 新設: `stocks/_search_status`・`_no_results`
- 削除: `DummyStocks`
- 変更しないもの: routes・layout・home の view・モデル

### Goals
- `GET /stocks?q=` で品名を部分一致検索する（英字の大文字小文字を区別せず、前後の空白を除去し、ワイルドカード文字をエスケープ）。
- JS を使わずに動くフォーム。入力値の保持、クリア、`focus=search` による autofocus。
- 件数表示（`role="status"`）と、0 件専用の空状態。
- N+1 を起こさない実データ表示。

### Non-Goals
- カテゴリチップによる絞り込み（`filter`、TICKET-019）。チップは静的なまま残す。
- インクリメンタルサーチ（JS）、表記ゆれの吸収（全角半角、ひらがなカタカナ）。
- 空状態の磨き込み（TICKET-018）。
- ページング。

## Architecture

```mermaid
graph TB
    Req[GET /stocks q focus filter]
    Ctl[StocksController index]
    Search[StockSearch]
    Rel[Stock includes item location box by_expiry]
    Pres[StockCardPresenter]
    Index[stocks index]
    Bar[_search_bar]
    Status[_search_status]
    Card[_stock_card]
    NoRes[_no_results]
    Empty[_empty_state]

    Req --> Ctl
    Ctl --> Search
    Search -->|call relation| Rel
    Ctl -->|map| Pres
    Ctl --> Index
    Index -->|query autofocus| Bar
    Index -->|query count| Status
    Index -->|results| Card
    Index -->|q あり 0 件| NoRes
    Index -->|q なし 0 件| Empty
```

- 検索の条件組み立てはクエリオブジェクトに集約し、コントローラは組み立てて渡すだけにする。
- partial はすべて locals で受け取り、インスタンス変数を参照しない（structure.md）。

## Components and Interfaces

### StockSearch（`app/queries/stock_search.rb`）
```ruby
class StockSearch
  MAX_QUERY_LENGTH = 100

  # @param query [Object] params[:q]。文字列以外は nil 扱い
  def initialize(query)
  # @return [String, nil] 前後の空白（全角を含む）を除去し、100 文字までに切り詰めた検索語。空なら nil
  def query
  # @return [Boolean]
  def active?
  # @param relation [ActiveRecord::Relation<Stock>] 並び順や includes 済みの relation
  # @return [ActiveRecord::Relation<Stock>] active? でなければ relation をそのまま返す
  def call(relation = Stock.all)
end
```
- 条件: `relation.joins(:item).where("items.name ILIKE ?", "%#{Stock.sanitize_sql_like(query)}%")`
- 不変条件: SQL へはプレースホルダで渡す。relation の順序と includes を保つ。

### LocationLabel（`app/presenters/location_label.rb`）
```ruby
module LocationLabel
  UNSET = "場所未設定"
end
```
- `HomeDashboard::UNSET_LOCATION_LABEL = LocationLabel::UNSET`（互換のため定数を残す）
- `StockCardPresenter::NO_LOCATION_LABEL = LocationLabel::UNSET`

### StocksController#index
```ruby
def index
  today = Date.current
  @search = StockSearch.new(params[:q])
  stocks = @search.call(Stock.includes(:item, :location, box: :location).by_expiry)
  @stocks = stocks.map { |stock| StockCardPresenter.new(stock, today:) }
  @autofocus_search = params[:focus] == "search"
end
```
- `params[:filter]` は参照しない（TICKET-019）。
- `params[:q]` が配列やハッシュの場合も `StockSearch` 側で nil 扱いにするため、例外は発生しない。

### View
| Partial | locals | 内容 |
|---------|--------|------|
| `_search_bar` | `query:`（String / nil）、`autofocus:`（Boolean） | フォーム `form[role=search][action=/stocks][method=get]`（`data-testid="stock-list-search"`）、`label.sr-only[for=stock-search-q]`、`input#stock-search-q[name=q][value][enterkeyhint=search]`（`autofocus:` が true のときのみ `autofocus`）、`query` があるときだけクリアリンク `a[href=/stocks][aria-label=検索条件をクリア]`（アイコン `close`）、`button[type=submit].sr-only`「検索」 |
| `_search_status` | `query:`、`count:` | `p[role=status][data-testid=stock-search-status]`「「牛乳」の検索結果 2件」。index 側で `query` があるときだけ描画する |
| `_no_results` | `query:` | `section[data-testid=stock-list-no-results]`、アイコン `search_off`、「「xx」に一致する備蓄はありません」、`a[href=/stocks]`「検索をクリア」 |
| `_empty_state` | なし | 既存（q なしで 0 件のとき） |

- index の分岐:
  - `@stocks.any?` → カード一覧
  - `@search.active?` → `_no_results`
  - それ以外 → `_empty_state`
- 件数表示は `_search_status` として検索バーの直下（チップの前）に置く。
- 見た目: FIX の検索バーのクラスはそのまま維持する。form 自体は余白を持たないラッパーとし、元の div のクラス（`px-4 pt-4 pb-2`）を form に移す。

## Error Handling
| 入力 | 対応 |
|------|------|
| `q` 未指定 / 空 / 空白のみ | 全件表示。件数表示とクリアは出さない |
| `q[]=x` / `q[a]=b` | nil 扱いで全件表示（500 にしない） |
| `q` に `%` `_` `\` | `sanitize_sql_like` でエスケープし、文字として一致させる |
| `q` が 100 文字超 | 100 文字までに切り詰める |
| `q` に HTML | 入力値・件数表示・0 件の文言のいずれも ERB でエスケープする |
| `filter=...` | 無視する |

## Testing Strategy
- **Unit `test/queries/stock_search_test.rb`**
  - 部分一致、英字の大文字小文字を区別しないこと
  - 前後の全角スペースの除去
  - 空白のみ・nil・配列・ハッシュ → 全件
  - `%` `_` `\` を文字として扱うこと
  - 100 文字での切り詰め
  - 並び順（`by_expiry`）と includes の維持
  - `active?` と `query` の値
- **Unit `test/presenters/location_label_test.rb`**: 定数の値、HomeDashboard と StockCardPresenter が同じ値を使うこと
- **Integration `test/controllers/stocks_controller_test.rb`**
  - fixtures のカード表示、期限の近い順
  - Stock が 0 件 → `_empty_state`
  - `q` で絞り込み、件数表示、入力値の保持、クリアリンク
  - 0 件 → `_no_results`（`_empty_state` は出さない）
  - `focus=search` → autofocus、`filter` を無視、`q[]` で 200
  - N+1 が無いこと（Stock を増やしてもクエリ数が一定）
  - XSS（検索語のエスケープ）
- **View `test/views/stocks_view_test.rb`**: DummyStocks を使っていたテストを fixtures ベースに置き換え、各 partial の locals を検証する
- **Static**: トークン検査（新しい partial を含む）

## Security
- SQL: プレースホルダと `sanitize_sql_like` を使う。
- XSS: ERB の既定エスケープを使い、`html_safe` は使わない。
- GET フォームのため CSRF トークンは不要（状態を変更しない）。

## Performance
- クエリ数は件数に依存しない（stocks + preload 4 本程度）。テストで「1 件と 3 件でクエリ数が同じ」ことを検証する。
- `items.name` の ILIKE はインデックスを使わない。家庭規模の件数では問題ないが、増加時は `pg_trgm` を検討する。

## Accessibility
- フォームは検索ランドマークとし、ラベルを関連付ける。送信ボタンは sr-only で置く（スクリーンリーダー利用者が明示的に送信できるようにする）。
- 件数は `role="status"` で読み上げられる。
- クリアのリンクと 0 件の空状態からのクリア導線にはアクセシブルネームを付ける。
- `autofocus` は `focus=search` で明示されたときだけ付ける。
