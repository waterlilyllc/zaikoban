# Research & Gap Analysis — domain-models

## Summary
- **Feature**: `domain-models`
- **Discovery Scope**: New Feature（既存アプリにドメインモデルを新規追加。Extension ではなく Greenfield 寄り）
- **Key Findings**:
  - `app/models` は `ApplicationRecord` のみ。`db/migrate` ディレクトリは未作成、`db/schema.rb` は `version: 0`（テーブル無し）。
  - `test/` には `controllers/home_controller_test.rb` と `test_helper.rb` のみ。`test/models` / `test/fixtures` は未作成で、`test_helper.rb` に `fixtures :all` も無い。
  - `config/application.rb` は `active_storage/engine` を require 済みだが、`active_storage_*` テーブルのマイグレーションは未作成（`bin/rails active_storage:install` 未実施）。
  - Gemfile にテスト拡張 gem（RSpec / FactoryBot / shoulda-matchers）は無い → Minitest + fixtures で統一するのが自然。
  - FIX UI（`docs/ui/stock-list-fixed.html`）のカードは「写真・名前・場所（アイコン+名称: `kitchen` / 冷蔵庫）・数量（`1/4 残り` = 端数あり）・期限ラベル（残り2日）・使ったボタン」、上部にカテゴリチップ（すべて / 食品 / 日用品 / 飲料 / 防災）を持つ。
  - steering `structure.md` の Domain Model (Planned) に Item / Stock / Location・Box / ShoppingListItem が既に列挙されている。

---

## Requirement-to-Asset Map

| Req | 要件概要 | 既存資産 | ギャップ | 分類 |
|---|---|---|---|---|
| Req 1 | Item（名前・カテゴリ・単位・メモ・しきい値） | なし | `items` テーブル / `Item` モデル新規 | Missing |
| Req 2 | Stock（数量・期限・場所・箱、端数対応） | なし | `stocks` テーブル（decimal 数量） / `Stock` モデル新規 | Missing |
| Req 3 | Location / Box 階層 | なし | `locations` / `boxes` テーブル・モデル新規 | Missing |
| Req 4 | ShoppingListItem（未購入/購入済み） | なし | `shopping_list_items` テーブル・モデル新規 | Missing |
| Req 5 | 集計（合計量・直近期限・在庫少なめ）・期限スコープ | なし | `Item#total_quantity` 等のメソッド、`Stock` スコープ | Missing |
| Req 6 | DB 制約・インデックス・schema.rb | `schema.rb`（空） | マイグレーション作成・schema.rb 再生成 | Missing |
| （写真） | TICKET-012 | `active_storage/engine` require 済 | Active Storage テーブル未作成 | Deferred（本チケット外） |

### 既存コンベンション（抽出）
- 命名: Rails 標準（単数モデル / 複数テーブル / snake_case）。steering で `Item` / `Stock` / `Location` が明記済み。
- テスト: Minitest（`ActiveSupport::TestCase`）、`parallelize(workers: :number_of_processors)` が有効。
- DB: PostgreSQL 15（部分インデックス・CHECK 制約が利用可能）。

### 統合面
- **並行チケットとの境界**: TICKET-002（デザイントークン）/ TICKET-005（一覧画面）が View / Controller / Route を変更中。本チケットは `db/` `app/models` `test/models` `test/fixtures` のみに限定する。
- **test_helper.rb**: `fixtures :all` が無い。共有ファイルの変更はコンフリクト源になるため、各モデルテストで `fixtures :all` を宣言する選択肢がある（Decision 4）。
- **予約語・名前衝突**: `Box` / `Location` / `Stock` は Ruby/Rails 標準クラスと衝突しない（`Location` は `ActionDispatch` 内部にも無し）。

---

## Implementation Approach Options

### Option A: 5 モデル正規化構成（Item / Stock / Location / Box / ShoppingListItem）
- Item 1 : N Stock、Location 1 : N Box、Stock は Location / Box を任意参照。ShoppingListItem は Item を任意参照。
- ✅ 内訳表示（TICKET-009）・場所/箱サジェスト（TICKET-013）を自然に表現できる
- ✅ steering の Planned Domain Model と一致
- ❌ テーブル数がやや多い（MVP としては許容範囲）

### Option B: Stock に場所・箱を文字列で直接保持（Location / Box モデル無し）
- ✅ テーブル数最小
- ❌ サジェスト（TICKET-013）で `DISTINCT` 依存、表記ゆれに弱い、アイコン（FIX UI の `kitchen`）を持てない
- ❌ steering と乖離

### Option C: Item に数量・期限を直接持たせ Stock を作らない
- ✅ 最小
- ❌ 内訳（TICKET-009: 場所・箱ごと / 複数在庫）を表現できず要件を満たさない

**推奨**: Option A。

---

## Architecture Pattern Evaluation

| 論点 | 選択肢 | 評価 |
|---|---|---|
| カテゴリ表現 | (a) Category テーブル (b) string-backed enum (c) integer enum | (b) を推奨。FIX UI のチップは固定 4 種で、MVP では編集不要。string 値で DB 可読性を確保し、Rails 7.1 の `enum ..., validate: true` で不正値をバリデーションエラーにできる |
| 数量型 | integer / decimal / 分数(2 列) | decimal(10,2) を推奨。`1/4 残り` を 0.25 で保持でき、表示側で分数表記に変換可能 |
| 買い物の状態 | boolean `purchased` / `purchased_at` datetime | `purchased_at` を推奨。状態と日時を 1 列で表現、購入済みリストを新しい順に並べられる |
| 未購入重複防止 | アプリ層のみ / 部分一意インデックス | 両方。PostgreSQL の部分インデックス `WHERE purchased_at IS NULL AND item_id IS NOT NULL` |
| 削除時挙動 | cascade / restrict / nullify | Item→Stock: destroy、Item→ShoppingListItem: nullify（名前を保持）、Location/Box→Stock: restrict_with_error |

---

## Design Decisions（引き継ぎ事項）

### Decision 1: 写真は本チケットで Active Storage を導入しない
- engine は require 済みだが、テーブル作成・`has_one_attached` は TICKET-012 で導入する。画像の保存先・バリアント（image_processing / libvips の Docker 対応）を伴うため、モデル定義チケットの範囲を超える。

### Decision 2: 在庫状態（期限ラベル・在庫状態）は算出値とし列を持たない
- 状態は日付・数量から導出できるため、保存すると不整合の原因になる。判定材料（合計量・直近期限・しきい値）のみモデルが提供する。

### Decision 3: 名前の正規化に Rails 7.1 `normalizes` を使用
- 前後空白除去を宣言的に記述でき、一意性検証と一意インデックスの判定対象を一致させられる。

### Decision 4: `fixtures :all` は各モデルテストで宣言
- 共有ファイル `test/test_helper.rb` は並行チケットと衝突しうるため、本チケットでは変更しない。

---

## Complexity & Risk
- **Effort**: S〜M（5 テーブル・5 モデル・テスト）
- **Risk**: Low。並行チケットとのファイル衝突は `db/schema.rb` のみが潜在リスク（他チケットはマイグレーションを作らない前提）。

## Risks & Mitigations
| リスク | 影響 | 対策 |
|---|---|---|
| 他チケットが同名モデル（例: `Stock`）を仮作成 | マージ衝突 | スコープを PR に明記。TICKET-005 はモデルを作らない前提をマネージャーと共有 |
| decimal の比較・表示誤差 | 合計量表示のずれ | `BigDecimal` で集計、表示整形はビュー側 |
| 部分一意インデックスとアプリ層バリデーションの乖離 | 競合時に例外 | 同条件で `validates :item_id, uniqueness: { conditions: -> { where(purchased_at: nil) } }` を定義 |

## Research Needed（設計フェーズで確定）
- Rails 7.1 の `enum` で `validate: true` が利用可能か → 7.1 で追加済み（確認済み）。
- `normalizes` は 7.1 で追加済み（確認済み）。

## References
- Rails 7.1 Release Notes（`normalizes`, `enum validate:`）
- `docs/ui/stock-list-fixed.html`
- GitHub Issues #15〜#30

---

## Design Review（validate-design 結果）

**判定: GO**

### Critical Issues（最大 3 件）
1. **数量 0 の Stock 行の扱い**（影響: 中）
   - 「使い切った」Stock を残すか削除するかは TICKET-010 の操作仕様に依存する。本設計では `quantity = 0` を許容（CHECK は `>= 0`）し、削除判断は TICKET-010 に委ねる。集計（`total_quantity` / `low_stock?`）は 0 行を含んでも正しく動作する。
   - 対応: design.md の Non-Goals に記載済み。PR で申し送る。
2. **`expiring_within` が期限切れを含む点の誤用リスク**（影響: 低〜中）
   - 名前から「未来のみ」と誤解される可能性がある。
   - 対応: design.md に明記し、テストで「期限切れを含む / NULL を含まない」を固定する。
3. **名前順の並び（ordered）が DB 照合順序依存**（影響: 低）
   - 日本語名は PostgreSQL の照合順序（コードポイント順に近い）で並ぶ。読み仮名順は MVP では不要。
   - 対応: TICKET-013（サジェスト）で必要なら読み仮名列を追加。

### Strengths
- アプリ層バリデーションと DB 制約（CHECK / 部分 UNIQUE / FK の on_delete）が要件ごとに対応付けられ、二重に担保されている。
- 後続チケット（一覧・内訳・買い物・状態表示・seed）の読み取り契約が明示され、スキーマ変更なしに着手できる。

---

## Implementation Validation（validate-impl 結果）

**判定: GO**

| 観点 | 結果 |
|---|---|
| タスク完了 | 22/22（tasks.md すべて `[x]`） |
| 要件トレーサビリティ | Req 1.1〜6.6 の全 AC をモデルテストで検証（6.6 は差分レビューで確認） |
| テスト | `bin/rails test`: 95 runs, 206 assertions, 0 failures, 0 errors（既存 HomeController テスト含む・回帰なし） |
| スキーマ | `db:rollback STEP=5` → `db:migrate` 後も `db/schema.rb` に差分なし（可逆） |
| スコープ | 変更は `.kiro/specs/domain-models` `app/models` `db` `test/models` `test/fixtures` のみ |

### 設計からの差分（Warning）
- 名前の空白除去を 4 モデル共通の concern `NormalizesName`（`app/models/concerns/normalizes_name.rb`）に抽出。`String#strip` は全角スペースを除去しないため `[[:space:]]` で判定する。
- Rails 7.1 には `ActiveRecord::CheckViolation` が存在しないため、CHECK 違反は `ActiveRecord::StatementInvalid`（cause が `PG::CheckViolation`）として扱う。
