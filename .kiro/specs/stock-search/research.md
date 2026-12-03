# Research & Gap Analysis — stock-search

## Summary
- **既存資産**:
  - `StocksController#index`: `DummyStocks` を `StockCardPresenter` で包んで表示している。
  - `stocks/_search_bar`: `role="search"` の div と `name="q"` の input があるが、form は無い。
  - `stocks/_empty_state`: 「まだ備蓄が登録されていません」を表示する。
  - `Stock.by_expiry`: 期限 ASC、NULLS LAST、id の順。
  - `NormalizesName::SURROUNDING_SPACES`: 全角を含む前後の空白にマッチする正規表現。
  - fixtures: 牛乳 ×2、保存水（箱あり）、ティッシュ。
- **ギャップ**:
  - 検索ロジック、フォーム、件数表示、0 件の空状態、autofocus が無い。
  - 実データへの切り替えができていない。
  - `UNSET_LOCATION_LABEL` が HomeDashboard の中に置かれている。
- **推奨**:
  - クエリオブジェクト `StockSearch`（`app/queries/`）を新設し、モデルには手を入れない。
  - 検索 UI は partial に locals を渡す形で拡張する。

## Options
| 案 | 内容 | 評価 |
|----|------|------|
| A: モデルに `Stock.search(q)` を追加 | 呼び出しは簡潔 | モデルの責務が増える。TICKET-019 の filter と組み合わせるときの拡張性で劣る |
| **B: クエリオブジェクト `StockSearch`**（採用） | `StockSearch.new(q).call(relation)` | 正規化・サニタイズ・上限の処理を 1 か所にまとめられ、単体テストしやすい。filter も同じ形で追加できる |
| C: クライアント側の JS で絞り込み | 即時に反映できる | 新しい JS 依存を追加しない方針に反する。件数が増えると重い。却下 |

## Decisions
1. **正規化**
   - `q.to_s` から `NormalizesName::SURROUNDING_SPACES` で前後の空白を除去し、100 文字までに切り詰める。
   - 文字列以外（配列・ハッシュ）は nil として扱う。
2. **マッチング**
   - `joins(:item).where("items.name ILIKE ?", "%#{sanitize_sql_like(term)}%")` とする。
   - PostgreSQL の ILIKE で、英字の大文字と小文字を区別しない。
   - 全角と半角、ひらがなとカタカナの同一視は行わない（必要なら将来 `unaccent` や正規化カラムで対応する）。
3. **並び順**: 呼び出し側から渡す relation（`by_expiry` 済み）をそのまま使い、順序を保つ。
4. **N+1**: `includes(:item, :location, box: :location)` を使う。
   - `joins(:item)` と併用すると item は JOIN と preload の両方で扱われるが、件数に比例したクエリは発生しない。
   - クエリ数が件数に依存しないことをテストで確認する。
5. **フォーム**
   - `form_with url: stocks_path, method: :get`（GET なので CSRF トークンは付かない）。
   - `<label class="sr-only">` で入力欄にラベルを付け、送信ボタンも視覚的に隠す（`sr-only`）。
   - Enter による送信はブラウザ標準の implicit submission に任せる。
6. **クリア**: `stocks_path` へのリンクを置き、アイコンには `aria-label="検索条件をクリア"` を付ける。JS は使わない。
7. **件数表示**: `<p role="status">` に 「「牛乳」の検索結果 2件」 と表示する。
8. **0 件時**: `_no_results` partial を新設する（アイコン `search_off`、検索語、クリアのリンク）。
9. **autofocus**: `params[:focus] == "search"` のときだけ input に `autofocus` を付ける。
10. **filter パラメータ**: 読まずに無視する（TICKET-019）。
11. **LocationLabel**
    - `LocationLabel::UNSET = "場所未設定"` を新設する。
    - `HomeDashboard::UNSET_LOCATION_LABEL` は `LocationLabel::UNSET` を参照する形で残し、互換を保つ。

## Risks
| リスク | 緩和策 |
|--------|--------|
| 一覧の件数が増える（ページングが無い） | MVP の家庭規模では許容する。必要になればページングを別チケットで扱う |
| fixtures に依存したテストが他チケットの fixture 変更で壊れる | 件数を固定値で検証するのではなく、作ったデータに対して相対的に検証する |
| `autofocus` はモバイルでソフトキーボードを開く | `focus=search` が指定されたときだけ付ける（利用者が意図して検索欄へ移動した場合のみ） |

## Design Review（validate-design 結果）
**判定: GO**
- 指摘 1: q の長さに上限が無いと、巨大な LIKE パターンを受け付けてしまう → 100 文字で切り詰める（Req 2.8）。
- 指摘 2: 0 件の空状態の文言に検索語が入る → ERB の既定エスケープで出力し、XSS のテストを追加する。
