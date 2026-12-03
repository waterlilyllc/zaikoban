# Research & Gap Analysis — stock-card-ui

## Summary

- **対象**: 備蓄一覧カードに名前・場所・数量・期限を表示し、タップ可能にする。完了条件は「ダミーデータで複数カード表示」。
- **既存資産**:
  - `stocks/_stock_card`（TICKET-005）: モデルに依存しないローカル変数（`name` / `location_name` / `image_url` / `remaining_label` / `expiry_label`）を受け取る。全面リンク・「使った」ボタン・nil 時の表示切り替えは実装済み。
  - モデル（TICKET-021）:
    - `Stock(quantity decimal(10,2), expires_on date, item, location?, box?)`
    - `Item(name, unit?, category)`
    - `Location(name, icon?)`
    - `Box(name, location)`
  - トークン検査: `test/support/view_token_usage.rb`
- **ギャップ**:
  - Stock をカードのインターフェースに変換する層が無い。
  - ダミーデータが無い。
  - 期限の緊急度表示と場所アイコンの切り替えが無い。
  - 画像カラムがモデルに無い。
- **推奨**: Option B。`app/presenters/stock_card_presenter.rb`（PORO）を新設し、ダミーデータは `app/presenters/dummy_stocks.rb` で未保存のモデルインスタンスとして組み立てる。

## Requirement-to-Asset Map

| Req | 必要要素 | 既存 | ギャップ |
|-----|----------|------|----------|
| 1 | Presenter（PORO） | なし（`app/presenters/` 未存在） | Missing |
| 2 | 場所 / 箱の組み立て、アイコン | `Location#icon` カラムあり、`Stock#fill_location_from_box` は検証時にのみ実行 | 未保存インスタンスでは location が補完されない → presenter 側で `box&.location` にフォールバック |
| 3 | 数量の書式 | `decimal(10,2)` → 1/3 は 0.33 に丸められる | 0.33 / 0.67 を 1/3 / 2/3 として扱う対応表が必要 |
| 4 | 期限の文言と緊急度 | `expires_on` date | Missing。基準日を注入できるようにする |
| 5 | タップ UI | 全面リンクあり | フォーカスリングが無い。URL は presenter から渡す |
| 6 | ダミーデータ | なし。seed は TICKET-022 で並行作業中 | Missing。DB / seed に依存しない形で作る |
| 7 | トークン / スコープ | 共有のトークン検査 | 期限バッジの tone ごとの配色をトークンから選ぶ |

## Implementation Approach Options

### Option A: ヘルパメソッド（`StocksHelper#stock_remaining_label` など）
- ✅ ファイルが少ない。
- ❌ 値がグローバルなヘルパに散らばる。カード partial のダックタイピングと噛み合わず、単体テストも view コンテキストに依存する。

### Option B: Presenter（PORO）（推奨）
- ✅ partial のインターフェースをそのまま満たし、partial 側の変更が最小で済む。
- ✅ `Minitest` の単体テストで境界値をすべて検証できる。
- ✅ TICKET-008 / 009 での拡張（URL、数量操作）を 1 か所に集約できる。
- ❌ `app/presenters/` という新しいディレクトリが増える（Rails の autoload 対象なので設定は不要）。

### Option C: モデルに表示メソッドを追加
- ❌ 表示ロジックがモデルに漏れる。本チケットではモデルを変更しない制約にも違反する。

## Design Decisions

1. **Presenter は Stock を包む PORO**: `StockCardPresenter.new(stock, today: Date.current)`。`ActiveModel` などには依存しない。
2. **数量の分数表記**: scale 2 の端数を `{0.25=>"1/4", 0.33=>"1/3", 0.5=>"1/2", 0.67=>"2/3", 0.75=>"3/4"}` で分数に変換し、それ以外は末尾の 0 を除いた小数にする。`BigDecimal` で扱い、浮動小数の誤差を避ける。
3. **単位**: `Item#unit` があれば数量の後ろにそのまま付ける（例: `12ロール`、`1/2本`）。
4. **期限の緊急度**:
   - 期限切れ〜残り 3 日は `:danger`。FIX の例「残り2日」が error 配色であることに合わせた。
   - 残り 4〜7 日は `:warning`。
   - それ以降は `:normal`。
   - 配色は `error-container` / `tertiary-fixed` / `surface-container-high` の各トークンを使う。
5. **場所アイコン**: `Location#icon` があればそれを使い、無ければ `location_on` を既定にする（FIX は `kitchen` 固定だが、場所ごとに切り替えるのが本来の意図）。
6. **ダミーデータ**: `DummyStocks.build(today:)` が未保存の `Stock` / `Item` / `Location` / `Box` を返す。
   - 期限は基準日からの相対日付にし、表示パターンが日付に左右されないようにする。
   - TICKET-007 / 022 以降は、DB クエリ（`Stock.includes(:item, :location, box: :location).by_expiry`）に差し替える予定。
7. **画像**: モデルに画像カラムが無いため `image_url` は常に nil で、プレースホルダ枠を表示する（写真対応は後続）。
8. **URL**: presenter の `url` は `"#"` を返す。partial は「明示的に渡された local」→「`stock.url`」→「`#`」の順で採用する。

## Risks & Mitigations

| リスク | 緩和策 |
|--------|--------|
| 未保存の AR インスタンスを作る際にスキーマ情報の読み込みが走る | レコードへのクエリではないため許容する（カラム定義のキャッシュのみ）。テストで INSERT / SELECT が発生しないことを確認する |
| TICKET-003 も `app/presenters/` を作る可能性 | ファイル名が重ならないようにし、基底クラスなどは共有しない |
| 1/3 の丸め（0.33） | 対応表で吸収する。0.34 などは小数のまま表示する |

## Addendum: TICKET-003（PR #37）との規則の共有

PR #37 で `app/presenters/home_dashboard/` に次の規則が入った。
- 期限の文言（期限切れ / 今日まで / 残りN日）
- 至急の判定（3 日以下）
- 数量の書式（2.0 → `2ロール`、0.25 → `0.25L`）

これらはカードの規則と重複するため、マージ後に rebase して共通フォーマッタに抽出した。

| 規則 | ホーム（#37） | カード（本チケット） | 共通化 |
|------|--------------|---------------------|--------|
| 期限の文言 | 同じ | 同じ | `ExpiryLabel.text` |
| 至急の判定（≤3 日） | `urgent?` | `:danger` | `ExpiryLabel.tone` / `urgent?`（`URGENT_DAYS = 3`） |
| 注意（≤7 日） | なし（3 日超はすべて tertiary 配色） | `:warning` | `ExpiryLabel::WARNING_DAYS`（ホームの挙動は変えない） |
| 数量 | 小数表記 | 分数表記 | `QuantityLabel.call(…, fractions:)` |
| 場所未設定 | `HomeDashboard::UNSET_LOCATION_LABEL` | 同じ文言 | カードもこの定数を参照 |

- 期限バッジの warning 配色は、ホームの `bg-tertiary-fixed text-on-tertiary-fixed` に揃えた。

## Design Review（validate-design 結果）

**判定: GO**

| # | 指摘 | 対応 |
|---|------|------|
| 1 | `expiry_tone` の閾値（3 日 / 7 日）は仕様上の仮置き | presenter 内の定数にまとめ、変更が 1 か所で済むようにする |
| 2 | カード partial のインターフェースに `location_icon` / `expiry_tone` / `url` を追加 | 既存の view テストの Struct も拡張する。`url` は任意扱いにして後方互換を保つ |
| 3 | ダミーデータを本番でも表示してしまう | MVP の開発段階に限る暫定措置として design と PR に明記し、TICKET-007 / 022 で置き換える |
