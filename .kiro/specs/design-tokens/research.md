# Research & Gap Analysis — design-tokens

## Summary
- **Feature**: `design-tokens`
- **Discovery Scope**: Extension（TICKET-001 で構築済みのレイアウト / ホーム partial を拡張）
- **Key Findings**:
  - トークンは `app/views/layouts/application.html.erb` のインライン `tailwind.config` に `primary` / `secondary` と `fontFamily.sans` / `display` のみ直書きされている。角丸・その他カラーロールは未定義。
  - FIX HTML（`docs/ui/stock-list-fixed.html`）の `tailwind.config` は 47 色のカラーロール（重複なし）、`borderRadius`（DEFAULT / lg / xl / full）、`fontFamily`（headline / body / label）を定義している。`spacing` は空。
  - ホーム partial は `text-slate-800` / `text-slate-600` / `text-slate-700` / `border-slate-200` / `bg-white` / `bg-primary/10` など Tailwind 既定パレットを直書き（約 20 箇所）。任意 hex 値は現状ホームには無いが、FIX HTML 側には `text-[#335278]` 等が多数あり、移植時に再混入するリスクがある。
  - Material Symbols は `<link>` 読込のみで、`font-variation-settings` の共通定義やアイコン生成ヘルパは無い。FIX HTML では `style="font-variation-settings: 'FILL' 0;"` をインラインで都度指定している。
  - `config/application.rb` は `config.autoload_lib(ignore: %w(assets tasks))` を有効化済み → `lib/design_tokens.rb` を置けば Zeitwerk で `DesignTokens` として自動読込・開発時リロードされる。
  - CSP initializer は全てコメントアウト（CSP 無効）。インライン `<script>` / `<style>` は現状ブロックされない。
  - `ApplicationHelper` は空。Rails 既定の `helper :all` により `app/helpers/*_helper.rb` は全ビューで利用可能。
  - テストは `test/controllers/home_controller_test.rb` のみ（Minitest / IntegrationTest）。`test/helpers` / `test/lib` は未作成。

---

## Requirement-to-Asset Map

| Req | 要件概要 | 既存資産 | ギャップ | 分類 |
|---|---|---|---|---|
| Req 1 | トークン単一定義元・設定生成 | レイアウトのインライン config | 定義元モジュール新設、レイアウトから生成 | Missing |
| Req 2 | 47 色のカラートークン | primary / secondary のみ | 45 色の追加、Tailwind への登録 | Partial |
| Req 3 | 角丸トークン | 未定義（Tailwind 既定値） | DEFAULT/lg/xl/full の定義・登録、ホームの `rounded-lg` は継続利用可 | Missing |
| Req 4 | フォントトークン（Noto 優先） | `sans` / `display` 定義済み、Google Fonts 読込済み | `body` / `headline` / `label` 追加、`sans-serif` フォールバック整備、見出しを `font-headline` へ | Partial |
| Req 5 | Material Symbols 設定・Icon helper | `<link>` 読込のみ | 共通 CSS（FILL/wght）、`icon` ヘルパ、ホームのアイコン置換 | Missing |
| Req 6 | ホームへの適用・直書き削減 | `slate-*` / `white` 直書き | トークンクラスへ置換 | Partial |
| Req 7 | 既存挙動維持・エスケープ | 既存テスト 13 件 | 生成 config のエスケープ、既存テストの維持 | Partial |
| Req 8 | スコープ境界 | — | やらないことの確認のみ | Covered |
| Req 9 | テスト可能性 | `test/controllers` のみ | `test/lib` / `test/helpers` 追加、直書き検出テスト | Missing |

### 既存コンベンション（抽出）
- layout は `<script id="tailwind-config">` に `tailwind.config = {...}` を記述（既存テストが `darkMode: "class"` 文字列・`#335278` を検証）。
- partial 最外殻に `data-testid` を付与し、request テストは `assert_select` で検証。
- 見出しは `font-display`、アイコンは `<span class="material-symbols-outlined">name</span>`。

### 統合面
- 並行作業中の TICKET-005（備蓄一覧）は master 上の `font-display` / `primary` を参照する可能性がある → `display` エイリアスと既存カラー名は維持する必要あり。
- レイアウト変更は全画面に影響するため、既存の `<head>` 要素（CDN script id、フォント link、CSRF/CSP）を崩さないこと。

---

## Implementation Approach Options

### Option A: レイアウトのインライン config を FIX の値で拡張するだけ
- **内容**: `application.html.erb` に 47 色・角丸・フォントを直書きで追加。
- **Pros**: 変更最小、追加ファイルなし。
- **Cons**: 単一定義元が ERB 内の JS リテラルとなり Ruby 側から参照・テストできない。将来の CSS 変数化やビルド統合時に再抽出が必要。Req 1.1/9.1 を満たしにくい。

### Option B: Ruby モジュール（`lib/design_tokens.rb`）を定義元にし、ヘルパで `tailwind.config` を生成（推奨）
- **内容**: `DesignTokens` モジュールに frozen Hash でトークンを定義。`DesignTokensHelper` が `theme.extend` 相当を JSON 化し、layout partial に埋め込む。`icon` ヘルパで Material Symbols 要素を生成。
- **Pros**: Ruby の単体テストで値を検証可能。Zeitwerk でリロード可。gem 追加なし。将来 `tailwind.config.js` 生成へ流用可能。
- **Cons**: ファイル数が増える（lib / helper / partial 2 本）。JSON 埋め込み時のエスケープを考慮する必要あり。

### Option C: `config/design_tokens.yml` + `config_for`
- **内容**: YAML にトークンを置き、`Rails.application.config_for(:design_tokens)` で読み込む。
- **Pros**: 非エンジニアでも編集しやすい。
- **Cons**: `config_for` は環境キー（`shared:`）が必要でキーがシンボル化される。YAML 変更はサーバ再起動まで反映されない。キー順・型（文字列 / 配列）の検証を別途要する。

### Option D: `tailwindcss-rails` でビルド統合
- steering（tech.md: MVP は CDN）と指示（gem 追加なし）に反するためスコープ外。

---

## Architecture Pattern Evaluation

| Option | 単一定義元 | テスト容易性 | 変更量 | steering 整合 | 評価 |
|---|---|---|---|---|---|
| A | △（ERB 内） | △（文字列一致のみ） | 小 | ○ | 不採用 |
| B | ○ | ○ | 中 | ○ | **採用候補** |
| C | ○ | ○ | 中 | ○ | 次点 |
| D | ○ | ○ | 大 | × | スコープ外 |

## Design Decisions（引き継ぎ事項）

### Decision 1: 定義元は `lib/design_tokens.rb`（Option B）
- autoload_lib が有効で追加設定不要。ドメインモデル（`app/models`）と分離でき、TICKET-021 と衝突しない。

### Decision 2: `tailwind.config` の外枠リテラルは維持
- `darkMode: "class"` を JS リテラルで残し、`theme.extend` のみを JSON 生成値で埋める。既存テスト（`darkMode: "class"` 文字列検証）と互換。

### Decision 3: Material Symbols は CSS + ヘルパで共通化
- `.material-symbols-outlined` の既定 `font-variation-settings` と `.icon-filled` 修飾をレイアウトの `<style>` に定義。`icon(name, filled:, class:)` ヘルパで `aria-hidden="true"` 付き `<span>` を生成する。

### Decision 4: `display` フォントは互換エイリアスとして残す
- TICKET-005 等の並行作業の破壊を防ぐ。ホームは `font-headline` に移行。

### Decision 5: 直書き検出は view ファイルの静的スキャンテストで担保
- `app/views/home/**/*.erb` を走査し、グレー系既定パレット・`white`/`black`・任意値色・素の `material-symbols-outlined` を禁止する。

## Complexity & Risk
- **Effort**: S（1〜3 日）。既存パターンの拡張で、新規技術は不要。
- **Risk**: Low。CDN の JIT が動的に読み込んだ設定で全クラスを生成できるかは CDN 既定挙動で保証される。

## Risks & Mitigations
| リスク | 影響 | 対策 |
|---|---|---|
| JSON 埋め込みによるスクリプト脱出 | XSS | `ERB::Util.json_escape` を通す（値は静的だが防御的に） |
| 並行チケットが旧クラス（`font-display`）を利用 | 表示崩れ | エイリアス維持、既存カラー名を変更しない |
| Material Symbols 読込前のリガチャ文字露出 | ちらつき | `display=block` を指定、`aria-hidden` で読み上げ抑止 |
| 色トークン置換による視覚的変化 | デザイン差異 | FIX HTML と同一のロールを採用し、手動目視で確認 |

## Research Needed（設計フェーズで確定）
- ホーム各要素とカラーロールの対応表（surface / on-surface-variant / outline-variant / primary-fixed 等）。
- Material Symbols の `display=block` と `swap` の選択（アイコンフォントは `block` が Google 推奨）。

## References
- `docs/ui/stock-list-fixed.html` — FIX HTML（トークン値の基準）
- `.kiro/specs/home-layout/design.md` — TICKET-001 の設計
- Material Symbols ガイド（Google Fonts）: 可変軸 FILL / wght / GRAD / opsz
- Rails `ERB::Util.json_escape`

---

## Design Review（validate-design, 2026-12-03）

### Review Summary
3 層分離（Token / Helper / Layout partial）は steering（CDN 維持・gem 追加なし・直書き削減）と整合し、既存テスト互換も考慮されている。以下の指摘を design.md / requirements.md に反映済みのうえで **GO** と判断した。

### Critical Issues（反映済み）
1. **テスト配置の要件不整合**: 静的スキャンテストを `test/views` に置く設計に対し、Req 9.5 の配置先に `test/views` が無かった → Req 9.5 と Traceability を更新。
2. **body のフォントクラス重複**: `font-sans font-body` を併記すると同値クラスが重複し、どちらが正か曖昧 → `font-sans`（トークンで Noto Sans JP 優先に上書き）のみに統一。既存テスト `body.font-sans` と互換。
3. **アクセシビリティのコントラスト根拠**: 置換後の配色が AA を満たすか未検証 → 実測（`on-surface`/`surface` 16.26、`on-surface-variant`/`surface` 8.88、`primary`/`primary-fixed` 6.19、`secondary`/`secondary-container` 4.88）を design.md に記載。

### Design Strengths
- トークンが純 Ruby の frozen 定数で、単体テスト・将来のビルド統合（`tailwind.config.js` 生成）に流用できる。
- `icon` ヘルパで `aria-hidden` とエスケープを一元化し、FIX HTML の `style="font-variation-settings..."` 直書きを CSS 修飾クラスに置換できる。

### Decision
**GO** — タスク分解へ進む。

---

## Implementation Validation（validate-impl, 2026-12-03）

- **タスク**: 5 major / 10 sub-task すべて `[x]`
- **テスト**: `bin/rails test` → 48 runs, 389 assertions, 0 failures, 0 errors, 0 skips（既存 13 件を含めリグレッションなし）
- **要件トレーサビリティ**: Req 1–6, 7.1–7.3, 7.5, 9 は自動テストで検証済み。Req 7.4（外部リソース障害時のフォールバック）と 375px / 1280px の目視確認は手動 DoD として PR レビュー時に確認を依頼。Req 8 は差分確認で担保（`app/models` / `db` / `config/routes.rb` / stocks 系 / Gemfile の変更なし）
- **設計整合**: `lib/design_tokens.rb`、`app/helpers/design_tokens_helper.rb`、`layouts/_tailwind.html.erb`、`layouts/_fonts.html.erb` が design.md の Components と一致
- **Warning**: 手動 DoD（目視）が未実施（Playwright が利用できない環境のため）
- **Decision**: **GO**
