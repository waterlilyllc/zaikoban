# Research & Gap Analysis — item-breakdown

## Summary
- **Feature**: `item-breakdown`
- **Discovery Scope**: Extension（TICKET-008 の内訳 partial API を拡張する）
- **Key Findings**:
  - `items/_breakdown` は `rows:` と `row_partial:` を受け取る。場所のまとまりを「行」として渡し、行 partial を場所用に差し替えれば、枠（見出し・空状態）はそのまま使える。
  - `ItemsController#show` は `stocks: [:location, { box: :location }]` を事前読み込み済みである。まとめを Ruby 側で行えば、追加のクエリは出ない。`Location.ordered` / `Box.ordered`（name 順）は SQL のスコープなので使わず、同じ並び（name 順）をメモリ上で再現する。
  - `Stock.by_expiry` は「期限昇順・nil は最後・id」の順である。まとまり内の並びも同じ規則にする。
  - `LocationLabel` には、在庫の場所を求める `location_of`（場所が無ければ箱の所属場所）があるが、private である。まとめのキーにも同じ規則が要るので、公開して再利用する。
  - Stock の検証（`box_must_belong_to_location`）により、保存済みの在庫では「場所 ≠ 箱の所属場所」にはならない。まとめは `location_of(stock)` を場所、`stock.box` を箱として行う。
  - 既存の `ItemDetailPresenter::BreakdownRow`（在庫 1 行）と `breakdown_rows`（平坦な並び）は、まとまりに置き換わる。`_breakdown_row` partial は、場所名を含まない在庫行（数量と期限）に変わる。

## Requirement-to-Asset Map
| Req | 既存資産 | ギャップ |
|---|---|---|
| 1, 2 | `_breakdown` の API、`LocationLabel` | まとめる PORO、場所・箱の partial |
| 3 | `QuantityLabel`、`StockStatus.expiry_badge`、`shared/_status_badge` | 在庫行の partial（「期限なし」の表示） |
| 4 | `icon` / トークンスキャン | h3 / h4、`aria-labelledby` |
| 5 | 事前読み込み、クエリ数のテスト | 場所・箱を増やしたケースのテスト |

## Options
- **A: `ItemDetailPresenter` の中にまとめる処理を書く**。Cons: presenter が太り、単体テストが詳細画面全体に依存する。
- **B: `ItemBreakdown`（PORO）+ `Data.define` の値（LocationGroup / BoxGroup / StockEntry）**（推奨）。在庫の配列・単位・基準日だけを受け取るので、未保存のモデルでも網羅的に単体テストできる。`ItemDetailPresenter#breakdown_groups` が委譲する。

## Risks
| リスク | 対策 |
|---|---|
| 場所名が同じで別レコード（一意制約があるため起きない） | キーは場所の id（未保存のときは object_id）にする。表示順は名前 → id |
| 未保存の場所や箱（テスト用） | キーは `id \|\| object_id` |
| 見出しの id の重複 | `item-breakdown-location-<key>` / `-box-<key>`。場所未設定は `unset` |

## Design Review（validate-design）
- **判定: GO**
- **指摘 1（対応済み）**: 平坦な `breakdown_rows` を残すと、使われないコードが増える。廃止して `breakdown_groups` に一本化し、TICKET-008 のテストを更新する。
- **指摘 2（対応済み）**: 場所の決定規則を二重に持たないように、`LocationLabel.location_of` を公開して共有する。
- **指摘 3（許容）**: SQL の `Location.ordered` を使うと、追加のクエリが出る。同じ name 順をメモリ上で再現する（id を第 2 キーにして安定させる）。
- **強み**: 外枠の partial API を変えずに、行 partial の差し替えだけで拡張できる（TICKET-008 の設計どおり）。

## Implementation Validation（validate-impl）
- **判定: GO**
- タスク: 7 / 7 完了
- テスト: 全体 640 runs / 2181 assertions（origin/master #47 への rebase 後） / 0 failures / 0 errors
- 要件の追跡:
  - Req 1–3: `ItemBreakdown` と item_breakdown_test（場所の複数、箱の複数、箱の有無の混在、場所未設定、在庫 1 件、在庫なし、並び、小計、キー）、items/_breakdown_location / _breakdown_box / _breakdown_stock
  - Req 4: request テスト（h3 / h4 と aria-labelledby、ul / li、アイコンの aria-hidden、「小計」、見出し id の一意性、エスケープ）と、トークンスキャン
  - Req 5: request テストのクエリ数（場所・箱・在庫の追加で不変）と presenter のクエリ 0
  - Req 6.3: 変更は items の view・presenter、`LocationLabel`、ItemDetailPresenter だけ
- **注意点**: 場所・箱の名前順は Ruby の文字列比較（コードポイント順）である。DB の照合順序（`Location.ordered`）とは、日本語の並びが一致しない場合がある。現状は他の画面で場所一覧を並べていないため、影響はない。
