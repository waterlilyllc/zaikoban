# Research & Gap Analysis — status-display

## Summary
- **既存資産**:
  - `ExpiryLabel`: `text` / `tone` / `urgent?` / `days_until`。`URGENT_DAYS = 3`、`WARNING_DAYS = 7`。
  - `StocksHelper#expiry_badge_tone_classes`: 一覧カード専用の配色対応（3 段階）。
  - ホームの `_expiring`: `urgent?` で error / tertiary の 2 段階に切り替えている。
  - `Item#low_stock?`: `total_quantity <= (low_stock_threshold || 0)`。
  - `Stock.expiring_within(days, today:)`: 期限切れを含み、期限なしは除く。
  - `StockSearch`（クエリオブジェクト）。
  - home-navigation の design.md に `filter` の値の約束（expiring / restock / unstored）がある。
- **ギャップ**:
  - 状態の規則と見た目が 2 か所（一覧ヘルパーとホームの view）に分かれている。
  - 在庫状態（在庫なし / 残りわずか）の表示が無い。
  - `filter` を解釈する処理が無い。
  - 絞り込み状態の UI が無い。

## Decisions
1. **`StockStatus`（`app/presenters/stock_status.rb`）**
   - `Badge = Data.define(:kind, :tone, :text, :icon, :classes)` を返すファクトリにする。
     - `StockStatus.expiry_badge(days_left)`
     - `StockStatus.level_badge(total:, threshold:)`
   - 判定の規則（`level`、`needs_restock?`）も同じモジュールに置く。
   - 配色とアイコンの対応表 `STYLES` を 1 か所に置く。未知の状態は `fetch` で `KeyError` にする。
2. **在庫状態は品目単位で判定する**
   - `Item#low_stock?` は品目単位（全 Stock の合計）なので、判定もそれにそろえる。
   - 一覧のカードは Stock 単位だが、同じ品目のカードには同じ在庫状態を表示する。こうすると `filter=restock` の結果とも一致する。
   - Stock 単位で判定すると、同じ品目の 2 つの在庫のうち 1 つだけが「残りわずか」と表示されるのに、restock の絞り込みには出てこない、という矛盾が起きる。そのため Stock 単位にはしない。
3. **品目ごとの合計はコントローラで 1 回集計する**
   - `Stock.where(item_id: ids).group(:item_id).sum(:quantity)` を `StockCardPresenter.new(stock, today:, item_total:)` に渡す。
   - `item_total` を省略した場合は `item.total_quantity` にフォールバックする（後方互換）。
   - `includes(item: :stocks)` で読み込む案は、全在庫を読み込むことになり重いので採用しない。
4. **`out` の条件**
   - 合計が 0 なら `out` とする。`threshold` が未設定でも同じ（`low_stock?` も true になる）。
   - `low` は `threshold` があって `0 < total <= threshold` のとき。
   - それ以外は `enough`。
   - `needs_restock?` は `out` または `low` で、`low_stock?` と同じ結果になる（テストで確認する）。
5. **カードの在庫状態バッジは `out` / `low` のときだけ表示する**
   - `enough` を全カードに出すとノイズになり、FIX の見た目から外れるため。
   - 期限バッジは従来どおり表示する。
6. **ホームのそろえ方（PM 決定）**
   - `_expiring` は `StockStatus.expiry_badge(days_left)` を使う。12 日のデモデータは tertiary から normal（`surface-container-high`）の配色に変わる。
   - `_restock` には在庫状態バッジを追加する。
   - 値オブジェクトに `expiry_badge` / `level_badge` を追加し、既存のメソッドは残す。
7. **`StockFilter`（`app/queries/stock_filter.rb`）**: `StockSearch` と同じ形にする。
   - `expiring`: `relation.merge(Stock.expiring_within(ExpiryLabel::WARNING_DAYS, today:))`
   - `restock`: `relation.where(item_id: <補充が必要な item の id を返すサブクエリ>)`
     - サブクエリは `Item.left_joins(:stocks).group("items.id").having("COALESCE(SUM(stocks.quantity), 0) <= COALESCE(items.low_stock_threshold, 0)").select("items.id")`
   - `unstored`: `relation.where(location_id: nil, box_id: nil)`
8. **絞り込みの UI**
   - `_filter_status` partial を作る。`role="status"` の中に「絞り込み: 期限が近いもの 2件」と解除リンク（`stocks_path(q:)`）を置く。
   - 検索フォームは `filter` を hidden で保持する。検索のクリアリンクは `stocks_path(filter:)` にする。
   - 0 件時の空状態 `_no_results` に、`query` に加えて `filter_label` を渡せるようにする。
9. **カテゴリチップ**（すべて / 食品…）は対象外で、静的なまま残す。

## Risks
| リスク | 緩和策 |
|--------|--------|
| ホームの期限の配色が変わる（PM 決定） | ホームのテストを 3 段階の期待値に更新し、PR に明記する |
| `restock` のサブクエリで GROUP BY に含まれない `items.low_stock_threshold` を参照している | PostgreSQL は主キーで GROUP BY した場合の関数従属を許可する。テストで確認する |
| ホームの値オブジェクトを変更する | メソッドを追加するだけで、既存の公開メソッドは維持する |
| 合計の集計で 1 クエリ増える | 件数に比例しない（N+1 テストで確認する） |

## Design Review（validate-design 結果）
**判定: GO**
- 指摘: `item_total` を受け取る口が、presenter を差し替える際の暗黙の前提になる → 省略時は `item.total_quantity` にフォールバックし、design にも明記する。
- 指摘: hidden の `filter` に未知の値が渡った場合 → 正規化済みの `StockFilter#key`（既知の値のみ）だけを出力する。

## Implementation Validation（validate-impl 結果）
**判定: GO**
- 要件 1〜8 をすべてテストで確認した（StockStatus の境界値、`needs_restock?` と `Item#low_stock?` の一致、StockFilter の各条件・正規化・単一クエリ、バッジの属性と文言、一覧とホームへの適用、絞り込み UI、N+1 なし）。
- スコープ: `config/routes.rb`・layout・items と shopping の view・`StockCardPresenter#url` に差分なし。
- 残課題（スコープ外）
  - ホームはデモデータのまま。サマリー件数と各セクションは、実データ化のときに `StockFilter` / `StockStatus` を使って算出する想定。
  - カテゴリチップ（すべて / 食品…）は静的なまま。
  - `StockCardPresenter#expiry_label` / `#expiry_tone` は view からは使われなくなったが、互換のため残した。
