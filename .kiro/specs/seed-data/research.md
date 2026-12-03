# Research & Gap Analysis — seed-data

## Summary
- **Feature**: `seed-data`
- **Discovery Scope**: Extension（TICKET-021 で定義済みのモデルにデータ投入機能を追加）
- **Key Findings**:
  - `db/seeds.rb` は Rails 生成直後のコメントのみ。seed ロジックは未実装。
  - 5 モデル（Location / Box / Item / Stock / ShoppingListItem）と制約は TICKET-021 で実装済み。スキーマ変更は不要。
  - `config.autoload_lib(ignore: %w(assets tasks))` により `lib/` 直下はオートロード対象。既存の `lib/design_tokens.rb` + `test/lib/design_tokens_test.rb` という「lib モジュール + test/lib」パターンがある。
  - `config.time_zone` は未設定（UTC）。`Date.current` は UTC 基準になる（JST とは日付が最大 9 時間ずれる）。
  - Stock には自然キーが無い（同一 Item・場所・箱・期限の行が複数あり得る）。冪等化にはキー設計が必要。
  - ShoppingListItem には「1 Item につき未購入 1 件」の部分一意インデックスがある。seed 定義がこれに違反しないよう注意が必要。
  - テストでは他テストクラスの fixtures（牛乳・お米・ティッシュ等、seed と同名の Item を含む）が同じ DB に残り得る。

---

## Requirement-to-Asset Map

| Req | 要件概要 | 既存資産 | ギャップ | 分類 |
|---|---|---|---|---|
| Req 1 | 場所・箱 | Location / Box モデル | データ定義と投入処理 | Missing |
| Req 2 | Item / Stock（カテゴリ網羅・FIX UI 再現・内訳） | Item / Stock モデル、`Item::CATEGORY_LABELS` | データ定義 | Missing |
| Req 3 | 期限バリエーション（相対日付） | `Stock#expires_on`、`Stock.expiring_within` | 相対日数で定義する仕組み | Missing |
| Req 4 | 数量・在庫状態 | `Item#low_stock?`（decimal 数量） | データ定義 | Missing |
| Req 5 | 買い物リスト | ShoppingListItem（`purchased_at`） | データ定義（部分一意制約に留意） | Missing |
| Req 6 | 冪等性・ロールバック | `find_or_initialize_by` / トランザクション | Stock の同定キー設計 | Missing（要設計） |
| Req 7 | production ガード・結果表示 | なし | 環境判定・環境変数・例外 | Missing |
| Req 8 | テスト容易性 | `lib/` + `test/lib/` パターン | ローダー新規 + テスト | Missing |

---

## Implementation Approach Options

### Option A: `db/seeds.rb` に直接記述
- ✅ 最小・Rails 慣習どおり
- ❌ テストから呼びにくく（`load` するしかない）、実行日・環境の注入ができない。Req 8 を満たしにくい

### Option B: `lib/demo_seed.rb`（ローダークラス）+ `db/seeds.rb` は委譲のみ
- ✅ 既存の `lib/design_tokens.rb` パターンと一貫。`today:` / `env:` / `allow:` を注入してテスト可能
- ✅ データ定義（定数）と投入処理を同一ファイルで見通せる
- ❌ `lib/` はオートロード対象のため、ファイル名とクラス名を一致させる必要がある（`DemoSeed`）

### Option C: `app/services/demo_seed.rb`
- ✅ 「Service Objects は app/services」という steering に合致
- ❌ アプリ本体の実行時コードではない（開発/デモ専用）ため、`app/` に置くと本番イメージの eager load 対象になる。`lib/` の方が意図が明確

### Option D: YAML / fixtures を seed として流用
- ✅ データが宣言的
- ❌ 相対日付・冪等アップサート・production ガードを別途書く必要があり、結局ローダーが要る

**推奨**: Option B。

---

## 冪等化方式の比較（Req 6）

| 方式 | 内容 | 評価 |
|---|---|---|
| (a) find_or_create_by! のみ | 無ければ作成、あれば何もしない | 再実行で期限が「作成日基準」のまま古くなる。手動変更を戻せない（Req 6.2 ×） |
| (b) 全削除 → 再作成 | seed 対象テーブルを delete_all | seed 定義外のレコードも消える（Req 6.3 ×）。ID が変わる |
| (c) 自然キーで find_or_initialize_by → 属性を定義値で上書き | Location: name、Box: (location, name)、Item: name、Stock: (item, location, box)、ShoppingListItem: name | Req 6.1〜6.3 をすべて満たす。Stock は「1 Item × 場所 × 箱 で 1 行」を seed 定義の制約とする |

**推奨**: (c)。Stock の自然キー一意性は seed 定義側のテストで担保する。

---

## Risks & Mitigations
| リスク | 影響 | 対策 |
|---|---|---|
| テスト DB に fixtures が残っている | 件数・同名 Item 衝突でテストが不安定 | テストの setup で 5 テーブルを `delete_all`（トランザクション内なので自動ロールバック） |
| UTC 基準の `Date.current` | JST 早朝に「昨日」基準になる | 本チケットでは time_zone を変更しない（設定変更はスコープ外）。PR で申し送り |
| 未購入重複の部分一意制約 | seed 定義によっては RecordNotUnique | 未購入項目は Item ごとに 1 件までとする定義にし、テストで検証 |
| 本番誤投入 | 実データ汚染 | `Rails.env.production?` かつ `ALLOW_DEMO_SEED != "1"` で例外 |

## Research Needed（設計フェーズで確定）
- なし（既存モデル API のみで実現可能）。

## References
- `docs/ui/stock-list-fixed.html`（牛乳・冷蔵庫・1/4 残り・残り2日、カテゴリチップ）
- `.kiro/specs/domain-models/design.md`

---

## Design Review（validate-design 結果）

**判定: GO**

### Critical Issues（最大 3 件）
1. **Stock の自然キー (item, location, box) が利用者データと重なる場合の上書き**（影響: 中）
   - 例: 利用者が「牛乳 / 冷蔵庫」の在庫を追加した後に seed を再実行すると、最初に見つかった 1 行が定義値に上書きされる。
   - 対応: seed は「デモ・開発用に定義レコードを定義値へリセットする」ものと位置付け、design.md / PR に明記。本番では原則実行しない（ガードあり）。
2. **Result の件数が DB 全体の件数である点**（影響: 低）
   - 定義外レコードがある環境では「投入件数」と一致しない。
   - 対応: summary は「投入後の総件数」と表記する。テストは空 DB から検証する。
3. **未購入買い物項目の部分一意制約との衝突**（影響: 低）
   - 利用者が同 Item の未購入項目を別名で追加済みの場合、再実行が失敗（全体ロールバック）する。
   - 対応: Error Handling に既知の制約として記載済み。データは壊れない（トランザクション）。

### Strengths
- ロジックを `DemoSeed` に分離し `today:` / `env:` / `allow:` を注入可能にしたことで、相対日付・環境ガードを決定的にテストできる。
- バリエーション（期限 5 種・数量 4 種・買い物 2 状態）と各データ行の「意図」が表で対応付けられ、UI チケットが状態表示を確認しやすい。

---

## Implementation Validation（validate-impl 結果）

**判定: GO**

| 観点 | 結果 |
|---|---|
| タスク完了 | tasks.md すべて `[x]` |
| 要件トレーサビリティ | Req 1.1〜8.3 を `test/lib/demo_seed_test.rb`（30 テスト）で検証。8.3 は差分レビューで確認 |
| テスト | `bin/rails test`: 160 runs, 652 assertions, 0 failures, 0 errors（既存テストの回帰なし） |
| 実環境 | `zaikoban_dev_b` で `db:seed` を 2 回実行 → 件数同一、全レコード属性のダイジェスト一致 |
| production ガード | `RAILS_ENV=production bin/rails db:seed` が `DemoSeed::ProductionNotAllowed` で終了することを確認 |
| スコープ | 変更は `db/seeds.rb` `lib/demo_seed.rb` `test/lib/demo_seed_test.rb` と本 spec のみ。スキーマ変更なし |

### 補足（Warning）
- ロールバックのテスト（Req 6.4）は、骨格実装時点のトランザクションで既に満たされていたため Red を経ずに Green となった（特性テスト）。Rails のトランザクショナルテストは外側トランザクションが非 joinable のため、`ApplicationRecord.transaction` はセーブポイントとして動作し、例外時にロールバックされることを確認済み。
- 期限・購入日時の基準日 `Date.current` は `config.time_zone` 未設定のため UTC。JST の 0〜9 時に実行すると前日基準になる。
