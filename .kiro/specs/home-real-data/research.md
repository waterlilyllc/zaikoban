# Research & Gap Analysis — home-real-data

## Summary
- **規模**: データソースを 1 つ追加し（`HomeDashboard::DatabaseSource`）、`HomeController` で差し替える。view と値オブジェクトは契約どおりなので変更しない。
- **主な課題**: (1) サマリーの件数と「すべて見る」の絞り込み一覧の件数を一致させる。(2) 期限の基準日とクエリ数を一定に保つ。(3) デモデータを前提にした既存のホームのテスト（約 15 件）の書き換え。
- **推奨**: 件数とカードの抽出条件は、どちらも `StockFilter#call` の結果を起点にする。`DemoSource` とそのテストは削除する。

## 既存資産の調査

| 領域 | 既存 | ギャップ / 影響 |
|---|---|---|
| データソース契約 | `HomeDashboard.new(source:)`。source は `summary` / `expiring_stocks` / `restock_items` / `unstored_stocks` を持つ（home-demo-data の design.md） | DB を使う実装が無い |
| 絞り込み | `StockFilter.new(key, today:).call(relation)`。expiring（`Stock.expiring_within(WARNING_DAYS)`、期限切れを含む）、restock（在庫合計 ≤ 目安、または合計 0 の品目の在庫行）、unstored（場所・箱ともに nil） | 公開されているのは `call` だけ（`restock_item_ids` は private）。件数・カードとも `call(Stock.all)` から導ける |
| 備蓄一覧 | `StocksController#index` は、`StockFilter` の結果をそのまま 1 在庫行 = 1 カードで表示する | 「一覧の件数」は在庫行の数。在庫行の無い品目は一覧に現れない |
| 値オブジェクト | `ExpiringStock(id,name,quantity,unit,location_name,expires_on,days_left)`、`RestockItem(id,name,quantity,threshold,unit,in_shopping_list=false)`、`UnstoredStock(id,name,quantity,unit)`。いずれも id は品目の id（詳細リンク用） | なし |
| 表示用の規則 | `LocationLabel.location_of(stock)`（場所が無ければ箱の場所を使う）、`ExpiryLabel.days_until` | 場所名は `location_of` で取る（一覧・詳細と同じ規則） |
| 買い物 | `ShoppingListItem.unpurchased_item_ids(ids)`（1 クエリ。TICKET-017） | 補充カードの判定にそのまま使える |
| ルーティング | `item_or_stocks_path(id)` は、id があれば `/items/:id` | 実データでは常に詳細へ遷移する |
| テスト | `home_demo_data_test`（デモの値と「クエリ 0 件」を検証）、`home_navigation_test`（デモのカードは /stocks へ遷移）、`home_shopping_test` / `home_navigation_test` / `home_demo_data_test` は `DemoSource.stub(:new, …)` でデータを差し込んでいる、`demo_source_test`、`home_dashboard_test`（DemoSource との組み合わせ） | 実データ前提に書き換え、スタブ対象を `DatabaseSource` に変える |
| seeds | `DemoSeed`: 12 品目 13 在庫。要補充は 4 品目 4 在庫行、しまい待ちは 0 | 件数一致のテストに seed を使える |

## 論点と選択肢

### A. 「要補充」件数の単位
| 案 | 内容 | 評価 |
|---|---|---|
| A1（推奨） | 絞り込み一覧の在庫行数（`StockFilter("restock").call(Stock.all).count`） | 「すべて見る」の一覧と常に一致する（チケットの要件） |
| A2 | 要補充の品目数 | 1 品目に複数の在庫行があると一覧の件数とずれる。在庫行の無い品目（合計 0）も数えるため、一覧と一致しない |

※ 在庫行の無い品目（在庫を全て削除した品目）は、`StockFilter` の対象外のため一覧にもホームにも出ない。TICKET-010（使う）で在庫行を削除する仕様になる場合は、一覧側で「在庫なしの品目」を表す行を用意するなどのフォローが必要になる（PR で共有する）。

### B. 補充カードの抽出
- B1（推奨）: 絞り込み結果の item_id を元に品目を取り、在庫合計を SQL で集計（`SUM`）して少ない順・品名順に 2 件取得する（1 クエリ）。その後 `unpurchased_item_ids` で判定する（1 クエリ）。
- B2: 全品目を読み込み、`low_stock?` でメモリ上で絞り込む。データ量に比例して読み込みが増えるため不採用。

### C. DemoSource の扱い
- C1（推奨）: 削除する。実行経路でもテストでも不要になる。テストのデータ差し込みは `DatabaseSource.stub(:new, …)` で代替する。
- C2: テスト用に残す。使われないコードになり、契約の参照実装としても DatabaseSource とテストで十分なため不採用。

## 設計フェーズでの確認事項
- 期限カードの並びは `Stock.by_expiry`（一覧と同じ）。補充カードは在庫合計の少ない順、しまい待ちは `created_at` の新しい順。
- 「クエリ 0 件」のテストは、「データ量に依らず一定」のテストに置き換える。
- 空の DB を作るテストは、フィクスチャ（`fixtures :all` は test_helper で全テスト共通）を明示的に削除して行う。

---

## Design Review（validate-design 結果）

**判定: GO**

### 指摘事項（実装時に対応）
1. **「要補充」の件数の単位が、ホームのカードと異なる**: 件数は在庫行の数（一覧と一致させるため）だが、補充カードは品目単位。1 品目に複数の在庫行があると「要補充 3」に対してカードが 2 品目、といった表示になりうる。チケットの要件（件数 = 絞り込み一覧の件数）を優先し、PR で明示する。seed では要補充の 4 品目がいずれも在庫行 1 つなので一致する。
2. **在庫行の無い品目**: `StockFilter` の restock は在庫行が起点のため、在庫を全て削除した品目はどこにも出ない。TICKET-010（使う）の仕様次第で問題になるため、PR の懸念に挙げる。
3. **コミットごとに Green を保つ手順**: DatabaseSource の追加（単体テスト込み）→ HomeController の切り替え（ホームのテスト更新と DemoSource 削除を同じコミットで行う）の順に進め、どのコミットでも全テストが通るようにする。

### 良い点
- 件数とカードを `StockFilter#call` から導くため、ホームと一覧の条件が二重定義にならない。
- 値オブジェクトと view を変更せずに済み、データソース契約（TICKET-003）の設計どおりに差し替えられる。

---

## Implementation Validation（validate-impl 結果）

**判定: GO**（全テスト 716 runs, 0 failures / 0 errors、`zaikoban_test_b`）

| 観点 | 結果 |
|---|---|
| タスク | 1.1–1.5, 2, 3.1, 3.2 すべて完了 |
| 要件 1（切り替え） | `HomeController` → `DatabaseSource`、DemoSource とテストを削除（HomeRealDataTest で存在しないことを確認） |
| 要件 2（件数） | `StockFilter#call(...).count` を再利用。単体テストで絞り込みの件数と一致、request テストで seed の `/stocks?filter=…` のカード数と一致（3 件数とも 0 件同士ではない） |
| 要件 3–5（カード） | 上限・並び順・値の変換・`/items/:id` へのリンク・`in_shopping_list` を単体 + request で確認 |
| 要件 6（空・性能・基準日） | 空 DB で 0 件と空状態、全カードが出る状態からデータを増やしてもクエリ数が同じ、`today:` で期限の範囲が変わる |
| 設計との差 | なし。view・値オブジェクト・`HomeDashboard` 本体は無変更（コメントのみ更新） |

### 実装時の補足
- クエリ数の比較は、カードが 0 件の状態を基準にしない（事前読み込みのクエリがカードのあるときだけ発行されるため）。N+1 ではない。
- 表示の検証（ラベル・バッジ・エスケープ・アイコン）は `HomeDisplayTest`（旧 HomeDemoDataTest）に、契約を満たすスタブで引き継いだ。
- 「GET / のクエリ 0 件」のテストは実データ化に伴い廃止し、クエリ数一定のテストに置き換えた。

### 残る懸念（PR に記載）
- 在庫行の無い品目は、要補充の一覧・ホームのどちらにも出ない（StockFilter の仕様）。TICKET-010 で在庫行を削除する場合は追従が必要。
- 要補充の件数は在庫行の単位、補充カードは品目の単位（1 品目に在庫行が複数あると件数とカード数の印象がずれる）。
