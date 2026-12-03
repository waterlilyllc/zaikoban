# Research & Gap Analysis — home-demo-data

## Summary
- **Feature**: `home-demo-data`
- **Discovery Scope**: Extension（TICKET-001 / 002 のホーム画面に表示データ層を追加）
- **Key Findings**:
  - ホーム用の FIX HTML は Issue #3 で `<body>` が省略されている（「省略：FIXされたトップHTMLをここに配置」）。`docs/ui/` にも `stock-list-fixed.html` しかない。したがって「FIX 版相当」は、既存のホーム partial の構成と `stock-list-fixed.html` のカード表現を基準にする。
  - `stock-list-fixed.html` のカードは `bg-surface-container-lowest rounded-2xl p-4`。品名は `text-on-surface font-bold`、場所は `kitchen` アイコンと `text-on-surface-variant` の小さい文字、期限バッジは `bg-error-container text-on-error-container` で「残り2日」と表記している。任意値（`text-[24px]`, `shadow-[...]`）は使えないので（直書き検出テスト）、トークンと Tailwind 標準のスケールで置き換える必要がある。
  - `HomeController#index` は空で、view はインスタンス変数を使っていない。`_summary.html.erb` は「在庫あり」「要補充」の 2 つで、値は「—」。
  - TICKET-021 のモデルは揃っている。`Item#low_stock?`、`Item#total_quantity`、`Item#unit`、`Item#low_stock_threshold`、`Stock.expiring_within`、`Stock.by_expiry` があり、場所未設定の Stock（`location_id IS NULL`）がしまい待ちにあたる。将来のデータソースはこれらに対応付けられる。
  - 数量は `decimal(10,2)`。表示では `2.0` → `2` のように整形する必要がある。
  - `app/presenters` などの表示用ディレクトリはまだ無い。Rails は `app/*` 直下のディレクトリを自動で autoload パスに入れるため、追加の設定は要らない。
  - `test/test_helper.rb` は `fixtures :all` を宣言していないので、request テストでフィクスチャは読み込まれない。DB クエリ 0 件の検証がしやすい。

---

## Requirement-to-Asset Map

| Req | 要件概要 | 既存資産 | ギャップ | 分類 |
|---|---|---|---|---|
| Req 1 | データソース境界・値オブジェクト | なし | Dashboard / Source インターフェース / 値オブジェクトを新設 | Missing |
| Req 2 | 固定デモデータ | なし | DemoSource を新設（基準日を注入できる） | Missing |
| Req 3 | サマリー 4 件数 | `_summary`（2 枠・「—」） | 4 枠に拡張し、値を差し込む | Partial |
| Req 4 | 期限カード | なし | セクション partial、日数ラベル、色分け | Missing |
| Req 5 | 補充カード | なし | セクション partial | Missing |
| Req 6 | しまい待ちカード | なし | セクション partial | Missing |
| Req 7 | 空一覧・場所未設定 | なし | 空メッセージ、「場所未設定」のフォールバック | Missing |
| Req 8 | トークン・a11y | `icon` ヘルパ、直書き検出テスト | 新しい partial にも適用 | Partial |
| Req 9 | スコープ境界 | — | 確認のみ | Covered |
| Req 10 | テスト | request / lib / helper テスト | presenter テスト、クエリ 0 件テスト | Missing |

### 統合面
- 並行作業中の TICKET-005 はレイアウトの `<title>`、`config/routes.rb`、`app/views/stocks/*` を変更する → いずれも触らない。
- TICKET-004（導線）は同じホーム partial にリンクを追加する見込み → カードは `<li>` / `<article>` のままにして、リンクで包む余地を残す。
- TICKET-022（seeds）がマージされた後に、実データのデータソースへ切り替える想定。

---

## Implementation Approach Options

### Option A: view 内に固定値を直書きする
- **Pros**: 最速。
- **Cons**: 差し替えに view の全面書き換えが必要で、Req 1.2 を満たせない。テストも文字列一致しかできない。

### Option B: Presenter + 差し替え可能なデータソース + 値オブジェクト（推奨）
- `HomeDashboard`（presenter）が `source` を受け取る。`HomeDashboard::DemoSource` は固定データを `Data.define` の値オブジェクトで返す。
- **Pros**: view は値オブジェクトにしか依存しない。将来 `RecordSource` を追加するだけで切り替えられる。単体テストしやすい。
- **Cons**: ファイル数が増える（presenter、source、値オブジェクト）。

### Option C: ActiveRecord の非保存インスタンス（`Item.new` など）でデモデータを作る
- **Pros**: 実モデルとそのまま互換になる。
- **Cons**: `Item#total_quantity` などが関連を引くため DB クエリが発生しうる（Req 2.5 違反）。view が AR に依存し、Req 1.3 に反する。

## Design Decisions（引き継ぎ事項）
- **Decision 1**: Option B を採用する。presenter と値オブジェクトは `app/presenters/` に置く（autoload の設定は不要）。
- **Decision 2**: 値オブジェクトは Ruby 3.2 の `Data.define` で作る（不変で、キーワード引数が必須）。
- **Decision 3**: 日数ラベル（「今日まで」「期限切れ」「残りN日」）と警告判定（3 日以下）は値オブジェクトのメソッドにし、view に分岐ロジックを書かない。
- **Decision 4**: 数量の整形（`2.0` → `2`）も値オブジェクト側で行う。
- **Decision 5**: クエリ 0 件は `ActiveSupport::Notifications` の `sql.active_record` を購読して検証する（SCHEMA と TRANSACTION は除外）。

## Risks & Mitigations
| リスク | 影響 | 対策 |
|---|---|---|
| ホーム用の FIX HTML がないため見た目の基準が曖昧 | デザイン差異 | `stock-list-fixed.html` のカード表現に寄せ、PR で目視確認を依頼する |
| 固定日付だと日数がずれる | デモ表示が変わる | 基準日からの相対日数で定義し、基準日を注入できるようにする |
| TICKET-004 と同じ partial を編集して衝突する | マージ衝突 | 新しいセクションは別 partial に切り出し、既存 partial の変更は最小にする |
| 任意値クラスの再混入 | 直書き検出テストの失敗 | 標準スケール（`text-2xl` など）とトークンだけを使う |

## References
- `docs/ui/stock-list-fixed.html`（カード・期限バッジの表現）
- `.kiro/specs/domain-models/`（Item / Stock の属性・スコープ）
- `.kiro/specs/design-tokens/`（トークンと `icon` ヘルパ）

---

## Design Review（validate-design, 2026-12-03）

### Review Summary
Presenter + 差し替え可能なデータソース + 値オブジェクトの構成で、view が ActiveRecord から切り離されている。将来の `RecordSource` への対応付けも design.md に書かれている。以下の指摘を反映・記録したうえで **GO** と判断した。

### Critical Issues
1. **サマリー件数とカード件数の関係**: DemoSource はカード配列の件数からサマリーを算出するが、実データではカードを `limit` で絞るため一致しない。→ サマリーはデータソースが独立して返す契約のままにする（presenter で配列の件数から算出しない）。`RecordSource` は総件数を別に数える必要があることを design.md の対応付けに明記した。
2. **基準日のタイムゾーン**: `Date.current` は `config.time_zone`（未設定なので UTC）に依存する。日本時間の 0〜9 時は前日扱いになる。→ デモの日数は相対値なので表示は変わらない。タイムゾーンの設定は本チケットのスコープ外とし、PR の懸念事項として共有する。
3. **TICKET-004 との衝突**: 同じ partial にリンクが追加される予定。→ 新しいセクションは別 partial（`_expiring` / `_restock` / `_unstored`）に分け、カードの最外殻を `article` にして、後でリンクで包めるようにする（design.md に記載済み）。

### Design Strengths
- 日数ラベルや警告判定を値オブジェクトに閉じ込めているので、view に分岐が少なく、単体テストで境界値を押さえられる。
- DB クエリ 0 件を request テストで保証するので、デモデータが誤って DB に依存する回帰を防げる。

### Decision
**GO** — タスク分解へ進む。

---

## Implementation Validation（validate-impl, 2026-12-03）

- **タスク**: 5 major / 9 sub-task すべて `[x]`
- **テスト**: `bin/rails test` → 204 runs, 877 assertions, 0 failures, 0 errors, 0 skips（TICKET-005 / 021 のテストを含め、リグレッションなし。共通化された `test/support/view_token_usage.rb` による直書き検出も、新しい partial を含めて通過）
- **要件トレーサビリティ**: Req 1–8 と Req 10 は単体テスト（`test/presenters/`）と request テスト（`test/controllers/home_demo_data_test.rb`）で検証済み。Req 9 は差分で確認した（`db/`、`config/routes.rb`、`app/views/stocks/*`、レイアウト、`app/models` は変更なし）
- **設計整合**: design.md の Components（HomeDashboard、DemoSource、値オブジェクト 4 種、QuantityFormat、`_section` レイアウト partial と 3 セクション）と一致
- **軽微な差分（Warning）**: 「場所未設定」の定数を `ExpiringStock` から `HomeDashboard::UNSET_LOCATION_LABEL` に移し、`UnstoredStock#location_label` でも共有した（文言の重複をなくすため）
- **Warning**: 375px での目視確認は未実施（PR で依頼する）
- **Decision**: **GO**
