# Research & Gap Analysis — stock-actions

## Summary
- **Feature**: `stock-actions`
- **Discovery Scope**: Extension
- **Key Findings**:
  - `stocks.quantity` は `decimal(10,2)` で、`quantity >= 0` の CHECK 制約がある。上限は 99,999,999.99 である（`StockRegistration::QUANTITY_LIMIT = 100_000_000` と同じ考え方）。
  - 「買い物に追加」は #51 で実装済みである（`POST /shopping_list`、`items/_actions`）。参考にするパターンは、戻り先が `redirect_back_or_to ..., status: :see_other`、通知がトースト（flash notice / alert）であること。
  - `items/_actions` には、使う・補充が `aria-disabled` の非活性ボタンとして残っている（TICKET-008）。品目単位のボタンでは、どの在庫を減らすか（場所・期限）が決まらない。
  - 内訳の在庫行（`items/_breakdown_stock`、TICKET-009）は、`ItemBreakdown::StockEntry` を受け取る。行ごとの操作には、在庫の id、品名、場所名、数量 0 かどうかが要る。
  - 一覧カードの「使った」は `type="button"` の非活性ボタンで、`data-stock-action="use"` のフックを持つ。`StockCardPresenter` は Stock を包んでいるので、保存済みかどうかが分かる。
  - Rails 7.1 の `redirect_back_or_to` は、既定（`raise_on_open_redirects = true`）では他ホストの Referer を使わず、fallback に戻る。

## 選択肢

### ルートの形
- **A: `resource :consumption` / `resource :replenishment`**（stocks のネスト、推奨）
  - 操作を名詞のリソースとして表す REST の形で、#51 の `resource :purchase` と同じ流儀である。
  - コントローラが小さく、通知文や検証（下限 / 上限）の違いを分岐なしで書ける。
  - ルートの差分は stocks の行のブロックに収まる。
- **B: `resources :adjustments`（kind パラメータ）**
  - 1 つのコントローラで済むが、kind の検証と、文言の分岐が増える。
  - 将来、「移動」など別の操作を足すときに肥大化しやすい。

### 同時実行
- **A: `stock.with_lock`**（`SELECT ... FOR UPDATE` で行をロックし、再読み込みしてから計算・保存。推奨）
  - 使った量（残りが少ないときは残り全部）を正確に求めて通知できる。モデルの検証も通る。
- **B: `UPDATE stocks SET quantity = GREATEST(quantity - x, 0)`**
  - 1 文で済むが、実際に減った量を返すには `RETURNING` などが必要になる。

### 詳細画面のヘッダーの使う・補充
- **A: 削除し、内訳の行ごとの操作にする**（推奨）
  - 補充は、どの在庫（場所・期限）を増やすかが決まらない。使うも、利用者の意図（開封済みから使う等）と FIFO が一致するとは限らない。
  - 内訳は期限の近い順に並んでいるので、FIFO の候補は行の先頭として見える。
- **B: 期限の最も近い在庫（FIFO）に対して実行する**
  - 補充の対象が曖昧なまま残る。

## Risks
| リスク | 対策 |
|---|---|
| B さんの `items/_actions`（#51）への変更 | 使う・補充の非活性ボタンと注記だけを取り除く。買い物の分岐はそのまま残す |
| C さんの TICKET-012 がカード partial を変更中 | 変更は「使った」ボタンの 1 か所（div 内）に限る |
| 通知の要補充判定で追加のクエリが出る | 1 件の操作なので許容する（item.stocks の合計 1 クエリ） |

## Design Review（validate-design）
- **判定: GO**
- **指摘 1（対応済み）**: 数量 0 の行の「使う」を `disabled` にすると理由が伝わらない。`aria-disabled` と見た目で示し、押した場合はサーバが警告を返す（JS なしでも安全）。
- **指摘 2（対応済み）**: 通知の文言はコントローラに書かず、`StockAdjustmentMessage` に置いて単体テストする。
- **指摘 3（許容）**: 要補充の判定で追加のクエリが出るが、1 操作あたり 1 本である。
- **強み**: 規則が `StockAdjustment` に集約され、UI（行 / カード）はパスを持つボタンだけになる。#51 と同じ単数リソースの流儀である。

## Implementation Validation（validate-impl）
- **判定: GO**
- タスク: 7 / 7 完了
- テスト: 全体 754 runs / 2594 assertions / 0 failures / 0 errors。各コミットの時点で全体テストが緑であることを確認した。
- 要件の追跡:
  - Req 1–2: `StockAdjustment` / `StockAdjustmentMessage` と、その単体テスト（20 件）
  - Req 3: `Stocks::ConsumptionsController` / `ReplenishmentsController`（`StockAdjusting`）と adjustments_test（404、CSRF、外部の Referer、303）
  - Req 4: items/_breakdown_stock、items/_actions、items_controller_test / items_shopping_test
  - Req 5: stocks/_stock_card、`StockCardPresenter#use_path`、stocks_view_test、adjustments_test
  - Req 6.3: ルートの差分は stocks の行のブロック内だけ。view の変更は、在庫行、カードの「使った」、詳細の操作領域だけ
- 設計との差分: なし
