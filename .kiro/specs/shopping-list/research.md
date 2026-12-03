# Research & Gap Analysis — shopping-list

## Summary
- **Feature**: `shopping-list`
- **Discovery Scope**: Extension（既存モデル・デザイントークン・備蓄一覧の画面パターンに新画面を追加）
- **Key Findings**:
  - `ShoppingListItem` は `unpurchased`（created_at, id 昇順）/ `purchased`（purchased_at, id 降順）スコープ、`purchased?`、`belongs_to :item, optional: true` を持つ（TICKET-021）。Item は `total_quantity` / `low_stock?` をロード済み関連でメモリ集計できる。
  - 備蓄一覧（TICKET-005/006）は `StocksController#index` → Presenter（`StockCardPresenter`）→ partial 群（`stocks/_header` `_bottom_nav` `_empty_state` 等）の構成。表記は `QuantityLabel`（`fractions: true` で 1/4 等）に集約済み。
  - ルートは `root` / `resources :stocks, only: :index` / health check のみ。並行して TICKET-004（A）が routes.rb を、TICKET-007（C）が stocks の view / controller を変更中。
  - ボトムナビ: **stocks のナビには「買い物」スロットが無い**（ホーム / 備蓄一覧 / 履歴 / 設定）。**home のナビには「買い物」スロットがある**が、`<li>` のみでリンクではない（リンク化は TICKET-004 の範囲）。
  - `app/views/shared/` に共通部品（トースト）があり、`ViewTokenUsage` で view ディレクトリ単位の禁止パターン検査ができる。
  - クエリ数テストは `ActiveSupport::Notifications.subscribed(..., "sql.active_record")` パターンが既存テストで使われている。
  - タイムゾーンは Asia/Tokyo（#38）。購入日時の表示は日本時間になる。

---

## Requirement-to-Asset Map

| Req | 要件概要 | 既存資産 | ギャップ | 分類 |
|---|---|---|---|---|
| Req 1 | ルート・画面・タイトル | routes.rb, layout の `content_for :title` | ルート 1 行・コントローラ・view | Missing |
| Req 2 | 未購入セクション | `ShoppingListItem.unpurchased` | セクション partial・空状態 | Missing |
| Req 3 | 購入済み（新しい順・上限） | `ShoppingListItem.purchased` | 上限・購入日時表記 | Missing |
| Req 4 | 品名・数量・在庫情報 | `QuantityLabel`, `Item#total_quantity` / `#low_stock?` | 行の表示値を作るプレゼンタ | Missing |
| Req 5 | ヘッダー・ナビ・トークン | stocks の header / bottom_nav、ViewTokenUsage | 画面用 partial、token スキャン | Missing |
| Req 6 | a11y | icon ヘルパ | section / ul 構造 | Missing |
| Req 7 | N+1 回避 | `includes` / ロード済み集計 | クエリ数テスト | Missing |

---

## Implementation Approach Options

### ルーティング名
| 案 | URL / ヘルパ / コントローラ | 評価 |
|---|---|---|
| A. `get "shopping_list" => "shopping_lists#show"`（単数リソース） | `/shopping_list`, `shopping_list_path`, `ShoppingListsController#show` | URL は自然。ただし TICKET-016 の項目単位の更新（`PATCH /shopping_list/items/:id`）は別リソースが必要になる |
| B. `resources :shopping_list_items, only: :index` | `/shopping_list_items`, `shopping_list_items_path` | モデルと一致し、TICKET-016 は `only: [:index, :update]`、TICKET-017 は `:create` を足すだけ。URL がやや機械的 |
| C. `resources :shopping_list_items, only: :index, path: "shopping_list"` | `/shopping_list`, `shopping_list_items_path`, `ShoppingListItemsController#index` | B の RESTful さ（項目単位の update / create をそのまま追加可能）と、利用者向けの短い URL を両立。**推奨** |

### ナビゲーション
| 案 | 評価 |
|---|---|
| 既存 stocks ナビにスロット追加 | 「スロットへの href 追加のみ」の制約を超え、TICKET-007 と衝突しやすい |
| home ナビの `<li>` をリンク化 | TICKET-004（ホーム導線）の範囲と重複・衝突する |
| 本画面専用のナビ partial（home のスロット構成「ホーム / 備蓄 / 買い物 / 設定」に準拠）を新設 | 既存 partial を変更せずに済む。共通化は TICKET-004 / 023 で行う。**推奨** |

### 表示値の生成
- (a) view でモデルを直接参照 → 表記規則が view に散る
- (b) `ShoppingListItemPresenter`（`StockCardPresenter` と同じパターン）→ 単体テスト容易、TICKET-016 で状態表示を追加しやすい。**推奨**

## Risks & Mitigations
| リスク | 対策 |
|---|---|
| routes.rb の並行変更との衝突 | 追加は 1 行のみ。`resources :stocks` 行の直後に置く |
| ナビの不統一（画面ごとにスロット構成が異なる） | 本画面は home の構成に合わせ、統一は TICKET-004 / 023 に申し送り |
| 購入済みの肥大化 | 最新 20 件に制限（定数化） |
| 紐づく Item の在庫集計で N+1 | `includes(item: :stocks)` + ロード済み集計、クエリ数テスト |

## Research Needed
- なし。

---

## Design Review（validate-design 結果）

**判定: GO**

### Critical Issues（最大 3 件）
1. **ボトムナビの構成が画面ごとに異なる**（影響: 中）
   - stocks ナビ（ホーム / 備蓄一覧 / 履歴 / 設定）と home ナビ（ホーム / 備蓄 / 買い物 / 設定）が既に不一致。本画面は home の構成に合わせるため、stocks 画面からは買い物リストへ遷移できない。
   - 対応: 既存 partial を変更しない制約を優先し、共通ナビ化（`shared/_bottom_nav` など）を TICKET-004 / 023 へ申し送る。PR に明記。
2. **購入数量の単位の解釈**（影響: 低）
   - `ShoppingListItem#quantity` には単位が無く、紐づく Item の単位を流用する。未紐づけ項目は単位なしの数値表示になる。
   - 対応: MVP として許容。単位が必要になれば TICKET-017 で `unit` 列追加を検討。
3. **購入済み上限 20 件の妥当性**（影響: 低）
   - 根拠はモバイル 1〜2 スクロール分という目安。
   - 対応: 定数 `PURCHASED_LIMIT` にして変更容易にする。

### Strengths
- `path: "shopping_list"` 付きの `resources :shopping_list_items` により、利用者向け URL と RESTful な拡張性（TICKET-016 の update / 017 の create）を 1 行で両立している。
- TICKET-016 が依存する DOM 契約（ID・購入状態・状態アイコンの差し替え位置）を明示しており、次チケットの設計コストが小さい。

---

## Implementation Validation（validate-impl 結果）

**判定: GO**

| 観点 | 結果 |
|---|---|
| タスク完了 | tasks.md すべて `[x]` |
| 要件トレーサビリティ | Req 1〜7 を controller（9）/ presenter（9）/ view（13）/ トークンスキャン（7）テストで検証 |
| テスト | `bin/rails test`: 全件 Green（件数は PR 参照） |
| N+1 | `includes(item: :stocks)` なしでは 6 → 18 クエリに増加（Red を確認）、導入後は項目数によらず一定 |
| 目視 | demo seed のデータでヘッドレス Chromium（390px 幅）のスクリーンショットを確認。未購入 3 件（在庫少なめ強調）・購入済み 1 件（打ち消し線・購入日時）・ボトムナビの現在ページ表示 |
| スコープ | routes.rb は 1 行追加のみ。home のボトムナビは、TICKET-004（マージ済み）の「備蓄」スロットと同じ形で既存の「買い物」スロットをリンク化したのみ（+5/−3 行）。stocks の view・controller は未変更 |

### 設計からの差分（Warning）
- クエリ数テストはクエリキャッシュのヒットも数える。IN 句の並び次第でキャッシュ有無が変わり、件数が揺れるため。
- プレゼンタの単体テストでは、未保存 Item に build した stocks を `association(:stocks).loaded!` でロード済み扱いにして、コントローラの `includes` 後の状態を再現している。
