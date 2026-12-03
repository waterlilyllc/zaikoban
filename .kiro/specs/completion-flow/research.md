# Research & Gap Analysis — completion-flow

## Summary
- **Scope**: 状態を変える 5 操作の遷移・通知の規則化（主に監査）、在庫の追加後の完了バナーと入力済みの値、4 画面の戻る導線、テストの後片付け。
- **Key findings**:
  - 303 で戻っていないのは `stocks#create`（`redirect_to item_path`、既定 302）だけ。他の 4 操作は 303 で、トーストも出している。
  - 戻るリンクは 4 画面とも固定のパスで、ラベルもばらついている（「戻る」と「備蓄一覧へ戻る」）。備蓄一覧の戻るリンクだけフォーカスリングが無い。
  - 追加フォームの場所・箱の欄は `registration.location_name` / `box_name` を値に使う。そのため、`new` アクションで `StockRegistration.new(location_name:, box_name:)` を渡すだけで、フォームのマークアップを変えずに入力済みにできる（C の TICKET-012 と衝突しない）。
  - notice のトーストは 4 秒で自動的に消える（TICKET-020）。リンクを含む通知を自動で消すと、操作の時間制限になる（WCAG 2.2.1）。このため、トーストへのリンク追加ではなく、自動では消えない完了バナーにする。

## 操作の監査（現状）

| 操作 | 現在の遷移 | 状態 | トースト | 不足 |
|---|---|---|---|---|
| POST /stocks（成功） | 品目詳細 | **302** | notice「〇〇を登録しました（新しい場所…）」 | 303 にする。次の操作が無い |
| POST /stocks（失敗） | 再表示 | 422 | フォームのエラー概要 | なし |
| POST /stocks/:id/consumption・replenishment | 操作元 / 既定は品目詳細 | 303 | `StockAdjustmentMessage` | なし（`allow_other_host: false` 明示済み） |
| POST /shopping_list | 操作元 / 既定は買い物リスト | 303 | notice / alert | なし（load_defaults 7.1 で `raise_on_open_redirects` が有効。他ホストの Referer は既定へ） |
| POST・DELETE /shopping_list/:id/purchase | 買い物リスト#該当項目 | 303 | notice / alert | なし |

## 戻る導線（現状）

| 画面 | 現在 | ラベル | 要件 |
|---|---|---|---|
| /stocks | `root_path` | 戻る | ホームへ（ラベルを行き先に） |
| /stocks/new | `stocks_path` | 備蓄一覧へ戻る | 操作元（ホーム・一覧・詳細）/ 既定は一覧 |
| /items/:id | `stocks_path` | 備蓄一覧へ戻る | 操作元（ホーム・一覧・買い物）/ 既定は一覧 |
| /shopping_list | `root_path` | 戻る | ホームへ（ラベルを行き先に） |

## 選択肢

### 論点 A: 戻り先の判定
- **A1（採用）: 純粋なクラス `BackLink.resolve` と、view ヘルパ `back_link(default:, from:)`**。
  - 候補は return_to、次に Referer の順に見る。
  - 検証の手順:
    1. URL として解釈できる。
    2. 同一ホスト・ポートである（return_to は「/」で始まる相対パスに限る）。
    3. `Rails.application.routes.recognize_path(path, method: :get)` でルートに一致する。
    4. 一致した `controller#action` が、その画面で認めている候補に含まれる。
    5. 表示中のパスと異なる。
  - ラベルは行き先の `controller#action` から決める。
- A2: `redirect_back` 相当の `request.referer` をそのまま使う。オープンリダイレクトにはならない（リンクの href になるだけ）が、他ホストや自画面へのリンクができてしまうため不採用。

### 論点 B: 完了バナーの表示条件
- **B1（採用）: flash に専用のキー（`:stock_registered`、値は場所名・箱名の Hash）を入れる**。flash は次のリクエスト 1 回で消えるので、再読み込み・別経路では出ない。
- B2: クエリ（`?registered=1`）。再読み込み・ブックマークで出続けるため不採用。

### 論点 C: 次の操作の置き場所
- **C1（採用）: 品目詳細の本文上部に置く完了バナー**（`role` なし、自動では消えない）。登録結果の読み上げは既存のトースト（`role=status`）が担う。読み上げが重複しないよう、バナーには文の通知を入れずリンクだけ置く。
- C2: トースト内のリンク。自動で消えるため不採用（上記）。

## 制約・リスク
- **品目詳細で操作した後の戻り先**: 使う・補充の後は Referer が品目詳細自身になるため、戻り先は既定（備蓄一覧）に戻る。ホームから来た経路は保たれない。ホームのカードのリンクに return_to を付ければ保てるが、カードのリンクとホームのテストへの変更が広がるため今回は見送り、申し送る。
- **追加フォームの 422 再表示**: Referer は /stocks/new 自身になるため、戻り先は既定（備蓄一覧）になる。フォームに return_to の hidden を入れれば保てるが、フォームのマークアップは C（TICKET-012）が編集中のため見送る。
- **並行作業との衝突**:
  - A（TICKET-018 空状態）は一覧・買い物リストの空状態を変える。こちらはヘッダーの戻るリンクだけを触る。
  - C（TICKET-012）は `stocks/_form` を触る。こちらは `stocks/_form_header` と `StocksController#new`・`#create` の 1 行程度。
  - `StocksController` は C と同時に変更が入る可能性がある。リベースで解消する。

---

## Design Review（validate-design 結果）

**判定: GO**

### 指摘事項（実装時に対応）
1. **戻り先を判定する場所**: 戻り先は Referer 依存なので、ヘッダーの partial ではなくヘルパで 1 回だけ解決し、検証ロジックは純粋なクラス（`BackLink.resolve`）に閉じ込める。ルートの解釈には `recognize_path` を使い、例外は RoutingError だけを捕まえる。他の例外を握りつぶすと誤った戻り先を隠すため、それ以外は捕まえない。
2. **読み上げの重複**: 完了バナーを live region にすると、トーストの通知と二重に読み上げられる。バナーは静的な領域（見出し + リンク）にとどめる。
3. **並行作業との衝突**: `StocksController` と `stocks/_form_header` は C（TICKET-012）と近接している。変更は `new` / `create` の数行と戻るリンクの 1 行に限り、フォームの本体には触れない。

### 良い点
- 既存の 303 + トーストの規約を、表 1 つで全操作に適用・検証できる。
- 完了バナーの入力済みの値は、フォームオブジェクトの既存の属性を使うだけで実現でき、マークアップを変更しない。

---

## Implementation Validation（validate-impl 結果）

**判定: GO**（全テスト 820 runs, 0 failures / 0 errors、`zaikoban_test_b`）

| 要件 | 実装 | テスト |
|---|---|---|
| 1.1–1.6 遷移規則 | `StocksController#create` を 303 に（他の 4 操作は既に規則どおり） | `test/integration/completion_flow_test.rb`（全操作の状態・遷移先・トースト、他ホストの Referer） |
| 2.1–2.6 完了バナー | `RegistrationFollowUp`・`items/_follow_up`・flash `:stock_registered` | `test/presenters/registration_follow_up_test.rb`、`test/integration/registration_follow_up_flow_test.rb` |
| 3.1–3.3 入力済みの値 | `StocksController#new` の `prefill_params` | `test/controllers/stocks_new_prefill_test.rb` |
| 4.1–4.6 戻る導線 | `BackLink`・`BackLinkHelper`・4 画面のヘッダー | `test/presenters/back_link_test.rb`（拒否の各ケース）、`test/integration/back_links_test.rb` |
| 5.1 後片付け | `shopping_list_items_create_test` の `fixtures :all` を削除。同じ残りがあった `items_shopping_test` も削除 | 全テスト |

### 設計との差
- `BackLink` は `Data.define` のブロック形式ではなく、サブクラス形式（`class BackLink < Data.define(...)`）にした。ブロック内で定義した定数がトップレベルに漏れるため。
- 完了バナーの閉じるボタンのスクリプトは、テスト環境で nonce 属性が出ない（CSP 未設定）。そのため既存のテスト（追加フォームの絞り込みスクリプト）と同じく、`script` の内容で検証した。

### 残る懸念（PR に記載）
- 品目詳細で使う・補充をした後や、追加フォームを 422 で再表示した後は、Referer が自画面になる。このため戻り先は既定（備蓄一覧）になり、ホームから来た経路は保たれない。return_to をホームのカードのリンクやフォームの hidden に入れれば保てるが、ホームのマークアップと C のフォームに触れるため見送った。
- 完了バナーの「続けて追加」から開いた追加フォームの戻り先は、品目詳細（Referer）になる。連続登録で戻るを押すと直前の品目に戻る。これは意図どおりとした。

### リベース（#55 TICKET-018 のマージ後）
- TICKET-018 が `StocksController#new` に `name` パラメータの初期値を追加していた。入力済みの値を受け付けるキーを `name` / `location_name` / `box_name` に統一した（`PREFILL_KEYS`）。
- リベース後の全テストは 843 runs, 0 failures / 0 errors。
