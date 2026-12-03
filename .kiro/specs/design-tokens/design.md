# Technical Design — design-tokens

## Overview

本設計は、在庫番（Zaikoban）の UI デザイントークン（カラー・角丸・フォント・アイコン設定）を Ruby の単一定義元に集約し、Tailwind CSS（CDN）の `tailwind.config` をそこから生成する仕組みを定義する。あわせてホーム画面（TICKET-001 で実装済み）の配色・角丸・フォント・アイコンをトークン由来のクラスとヘルパに置き換え、Tailwind 既定パレットや任意値の直書きを排除する。

**Purpose**: 全画面で一貫したデザインを、トークン変更だけで一括反映できる状態にする。
**Users**: 画面を実装する開発者（直接）、ホーム画面を利用するエンドユーザー（間接、FIX HTML 準拠の配色）。
**Impact**: `application.html.erb` の `<head>` を partial に分割し、`tailwind.config.theme.extend` を Ruby 生成値に置換する。`lib/design_tokens.rb` と `app/helpers/design_tokens_helper.rb` を新設し、ホーム partial 4 本のクラスを置換する。

### Goals
- トークンの単一定義元 `DesignTokens`（frozen）を設け、レイアウトはそこから `theme.extend` を生成する
- FIX HTML の 47 色・角丸 4 段階・フォント（Noto Sans JP 優先）を Tailwind で利用可能にする
- Material Symbols の既定軸設定と塗りつぶし修飾、`icon` ヘルパを提供する
- ホーム画面からグレー系既定パレット・`white`/`black`・任意値色・素のアイコン span を排除する
- 上記を Minitest（lib / helper / request / 静的スキャン）で自動検証する

### Non-Goals
- 仮データ表示（TICKET-003）、導線接続（TICKET-004）、備蓄一覧画面（TICKET-005）、モデル（TICKET-021）
- `tailwindcss-rails` 等によるビルド統合、CSS カスタムプロパティ化
- ダークモード配色（`darkMode: "class"` 設定の維持のみ）
- spacing / shadow / typography scale のトークン化（FIX HTML の `spacing` は空。shadow は後続で検討）
- CSP の有効化（現状 initializer はコメントアウト。nonce 対応は別チケット）

## Architecture

### Existing Architecture Analysis
- `app/views/layouts/application.html.erb`: `<head>` に Tailwind CDN、インライン `tailwind.config`（primary / secondary / sans / display）、Google Fonts（Noto Sans JP / Plus Jakarta Sans / Material Symbols）を直書き。
- `app/views/home/_*.html.erb`: `slate-*` / `bg-white` / `bg-primary/10` を直書き、アイコンは `<span class="material-symbols-outlined">`。
- `config/application.rb`: `config.autoload_lib(ignore: %w(assets tasks))` 有効 → `lib/design_tokens.rb` は `DesignTokens` として autoload / reload される。
- 既存テスト `HomeControllerTest`（13 件）は `darkMode: "class"` 文字列、`#335278` / `#48654c`、`Noto Sans JP`、`script#tailwind-config`、`body.font-sans` 等を検証している → 全て維持する。

### Architecture Pattern & Boundary Map

採択パターン: **Token Module（データ）+ View Helper（表現）+ Layout Partial（配信）** の 3 層分離。

```mermaid
graph TB
    Tokens[lib design_tokens.rb DesignTokens]
    Helper[app helpers design_tokens_helper.rb]
    Layout[layouts application.html.erb]
    TwPartial[layouts _tailwind.html.erb]
    FontPartial[layouts _fonts.html.erb]
    HomeViews[home partials]
    CDN[Tailwind CDN JIT]
    GFonts[Google Fonts]

    Tokens -->|theme_extend Hash| Helper
    Helper -->|tailwind_theme_extend_json| TwPartial
    Helper -->|icon| HomeViews
    Layout -->|render| TwPartial
    Layout -->|render| FontPartial
    Layout -->|yield| HomeViews
    TwPartial -.->|script src| CDN
    FontPartial -.->|link stylesheet| GFonts
```

**Architecture Integration**:
- Selected pattern: データ（`DesignTokens`）と表現（ヘルパ / partial）を分離。トークンは Rails 非依存の純 Ruby で、単体テストが容易。
- Domain/feature boundaries: `lib/`（トークン定義）、`app/helpers/`（HTML/JS 生成）、`app/views/layouts/`（配信）、`app/views/home/`（利用）。`app/models` / `db` / `config/routes.rb` / stocks 系には触れない。
- Existing patterns preserved: `<script id="tailwind-config">` と `tailwind.config = { darkMode: "class", theme: { extend: ... } }` の外形、partial 最外殻の `data-testid`。
- New components rationale: 単一定義元（Req 1）、アイコン共通化（Req 5）、直書き検出（Req 9.4）のため。
- Steering compliance: tech.md「カラー・角丸・フォントはデザイントークンとして共通化し、ERB 側でのクラス直書きを減らす」「Tailwind CDN（MVP）」に準拠。gem 追加なし。

### Technology Stack

| Layer | Choice / Version | Role in Feature | Notes |
|-------|------------------|-----------------|-------|
| Token 定義 | Plain Ruby module（Ruby 3.2.8） | トークンの単一定義元 | `lib/` を Zeitwerk autoload |
| View 生成 | Rails 7.1 ActionView helper（`tag`, `ERB::Util.json_escape`） | config JSON 生成・アイコン要素生成 | 既存 |
| CSS | Tailwind CSS Play CDN（`plugins=forms,container-queries`） | 実行時 JIT でトークンクラス生成 | 既存・維持 |
| Fonts / Icons | Google Fonts: Noto Sans JP 400/500/700、Plus Jakarta Sans 400–800、Material Symbols Outlined（wght, FILL 可変） | タイポグラフィ・アイコン | Material Symbols は `display=block` に変更 |
| Testing | Minitest（`ActiveSupport::TestCase` / `ActionView::TestCase` / `ActionDispatch::IntegrationTest`） | 単体・ヘルパ・request・静的スキャン | 追加 gem なし |

## System Flows

```mermaid
sequenceDiagram
    participant B as Browser
    participant R as Rails (HomeController)
    participant L as Layout + partials
    participant H as DesignTokensHelper
    participant T as DesignTokens
    participant C as Tailwind CDN

    B->>R: GET /
    R->>L: render home/index within application layout
    L->>H: tailwind_theme_extend_json
    H->>T: theme_extend
    T-->>H: frozen Hash (colors, borderRadius, fontFamily)
    H-->>L: escaped JSON (html_safe)
    L->>H: icon("home", filled: true, class: "text-primary")
    H-->>L: span.material-symbols-outlined[aria-hidden]
    L-->>B: 200 HTML
    B->>C: load CDN script
    C-->>B: JIT CSS from tailwind.config (tokens)
```

サーバ側は同期・状態無し。トークンはプロセス内定数で、リクエスト毎の I/O は発生しない。

## Requirements Traceability

| Req | Summary | Components | Interfaces | Flows |
|-----|---------|------------|------------|-------|
| 1.1, 1.2 | 単一定義元・不変 | DesignTokens | `COLORS` / `BORDER_RADIUS` / `FONT_FAMILY` / `theme_extend` | — |
| 1.3, 1.4 | config をトークンから生成 | DesignTokensHelper, `_tailwind` | `tailwind_theme_extend_json` | System Flow |
| 1.5 | gem / ビルド不要 | 全体 | — | — |
| 2.1–2.3 | 47 色・primary/secondary 値・小文字 hex | DesignTokens | `COLORS` | — |
| 2.4 | 全色を `theme.extend.colors` に登録 | DesignTokensHelper, `_tailwind` | JSON `colors` | System Flow |
| 3.1, 3.2 | 角丸定義・登録 | DesignTokens, `_tailwind` | `BORDER_RADIUS` | — |
| 3.3 | ホームで角丸トークン使用 | home partials | class 属性 | — |
| 4.1–4.3 | フォント順序・display 互換 | DesignTokens | `FONT_FAMILY` | — |
| 4.4 | Google Fonts 読込 | `_fonts` | `<link>` | — |
| 4.5, 4.6 | body / 見出しのフォントクラス | layout, home partials | `font-sans`（= body）/ `font-headline` | — |
| 5.1–5.3 | Material Symbols 読込・既定軸・FILL 修飾 | `_fonts` | `<link>`, `<style>` | — |
| 5.4–5.8 | Icon helper | DesignTokensHelper | `icon(name, filled:, **html_options)` | System Flow |
| 5.9 | ホームのアイコンを helper 経由に | home partials | `icon` | — |
| 6.1–6.3 | トークンクラス使用・直書き禁止 | home partials | class 属性 | — |
| 6.4 | body 背景・文字色 | layout | `bg-surface text-on-surface` | — |
| 6.5 | testid / partial 維持 | home partials | `data-testid` | — |
| 7.1–7.3 | 既存構成維持・200 | layout, `_tailwind`, `_fonts` | — | — |
| 7.4 | 外部リソース障害時の可読性 | layout, `_fonts` | フォールバックフォント | Error Handling |
| 7.5 | JSON 安全埋め込み | DesignTokensHelper | `json_escape` | — |
| 8.1–8.6 | スコープ境界 | — | — | — |
| 9.1 | トークン単体テスト | DesignTokensTest | — | Testing |
| 9.2 | ヘルパテスト | DesignTokensHelperTest | — | Testing |
| 9.3 | request テスト | HomeControllerTest | — | Testing |
| 9.4 | 直書き静的スキャン | HomeViewTokenUsageTest | — | Testing |
| 9.5 | テスト配置 | `test/lib`, `test/helpers`, `test/controllers`, `test/views` | — | — |

## Components and Interfaces

### 概要

| Component | Domain/Layer | Intent | Req Coverage | Key Dependencies | Contracts |
|-----------|--------------|--------|--------------|------------------|-----------|
| DesignTokens | Token (lib) | トークン値の単一定義元 | 1.1, 1.2, 2.1–2.3, 3.1, 4.1–4.3 | なし (P0) | Service, State |
| DesignTokensHelper | View Helper | config JSON とアイコン要素の生成 | 1.3, 1.4, 2.4, 3.2, 5.4–5.8, 7.5 | DesignTokens (P0), ActionView (P0) | Service |
| layouts/_tailwind.html.erb | Layout Partial | CDN 読込と `tailwind.config` 出力 | 1.3, 2.4, 3.2, 7.1 | DesignTokensHelper (P0), Tailwind CDN (P1) | State |
| layouts/_fonts.html.erb | Layout Partial | Google Fonts 読込と Material Symbols 共通 CSS | 4.4, 5.1–5.3 | Google Fonts (P1) | State |
| layouts/application.html.erb | Layout | `<head>` 合成・`<body>` トークンクラス | 4.5, 6.4, 7.1, 7.2 | 上記 partial (P0) | State |
| home partials (4) | View | トークンクラスと `icon` による描画 | 3.3, 4.6, 5.9, 6.1–6.3, 6.5 | DesignTokensHelper (P0) | — |
| Tests (4 ファイル) | Test | 値・出力・適用・直書き禁止の検証 | 9.1–9.5 | Minitest (P0) | — |

### Token Layer

#### DesignTokens

| Field | Detail |
|-------|--------|
| Intent | カラー・角丸・フォントのトークンを不変データとして公開する |
| Requirements | 1.1, 1.2, 1.5, 2.1, 2.2, 2.3, 3.1, 4.1, 4.2, 4.3 |

**Responsibilities & Constraints**
- FIX HTML の `tailwind.config` と同名・同値で 47 色を保持（キーは kebab-case 文字列）
- 値は全て `#rrggbb` 小文字
- 全ての Hash / Array / String を deep freeze（Ruby の `frozen_string_literal` + `.freeze`）
- Rails / ActionView に依存しない（純 Ruby）

**Dependencies**
- Inbound: DesignTokensHelper（P0）、DesignTokensTest（P0）
- Outbound / External: なし

**Contracts**: [x] Service [x] State

##### Service Interface
```ruby
module DesignTokens
  # @return [Hash{String => String}] カラーロール名 => "#rrggbb"（47 件, frozen）
  COLORS = { ... }.freeze

  # @return [Hash{String => String}] "DEFAULT" | "lg" | "xl" | "full" => CSS length（frozen）
  BORDER_RADIUS = { ... }.freeze

  # @return [Hash{String => Array<String>}] "sans" | "body" | "headline" | "label" | "display" => フォント名配列（frozen）
  FONT_FAMILY = { ... }.freeze

  # Tailwind theme.extend 相当の構造を返す
  # @return [Hash{String => Hash}] { "colors" => COLORS, "borderRadius" => BORDER_RADIUS, "fontFamily" => FONT_FAMILY }（frozen）
  def self.theme_extend; end
end
```
- Preconditions: なし
- Postconditions: 返却値は常に同一の frozen オブジェクト
- Invariants: `COLORS["primary"] == "#335278"`, `COLORS["secondary"] == "#48654c"`, `FONT_FAMILY["sans"].first == "Noto Sans JP"`, `FONT_FAMILY["display"] == FONT_FAMILY["headline"]`

**フォント定義（確定値）**

| Key | 値 | 用途 |
|-----|----|------|
| sans | `Noto Sans JP`, `sans-serif` | Tailwind 既定 `font-sans` の上書き（後方互換） |
| body | `Noto Sans JP`, `sans-serif` | 本文 |
| headline | `Plus Jakarta Sans`, `Noto Sans JP`, `sans-serif` | 見出し（欧文 Jakarta / 和文 Noto） |
| label | `Plus Jakarta Sans`, `Noto Sans JP`, `sans-serif` | ラベル |
| display | headline と同値 | TICKET-001 互換エイリアス（新規利用非推奨） |

**Implementation Notes**
- Integration: `lib/design_tokens.rb` に配置し autoload_lib で読込
- Validation: DesignTokensTest で件数・値・形式・不変性を検証
- Risks: FIX HTML 更新時の追従漏れ → research.md に基準ファイルを明記

### View Helper Layer

#### DesignTokensHelper

| Field | Detail |
|-------|--------|
| Intent | トークンを Tailwind config JSON に変換し、Material Symbols のアイコン要素を生成する |
| Requirements | 1.3, 1.4, 2.4, 3.2, 5.4, 5.5, 5.6, 5.7, 5.8, 7.5 |

**Responsibilities & Constraints**
- `tailwind_theme_extend_json`: `DesignTokens.theme_extend.to_json` を `ERB::Util.json_escape` でエスケープし `html_safe` で返す
- `icon`: `<span class="material-symbols-outlined [icon-filled] [extra]" aria-hidden="true">name</span>` を返す。name は `tag` によりエスケープされる
- 状態を持たない

**Dependencies**
- Inbound: `layouts/_tailwind.html.erb`（P0）、home partials（P0）
- Outbound: DesignTokens（P0）、ActionView `tag` / `token_list`（P0）

**Contracts**: [x] Service

##### Service Interface
```ruby
module DesignTokensHelper
  ICON_BASE_CLASS = "material-symbols-outlined"
  ICON_FILLED_CLASS = "icon-filled"

  # @return [ActiveSupport::SafeBuffer] JSON（"<", ">", "&" は < 等にエスケープ済み）
  def tailwind_theme_extend_json; end

  # @param name [String, Symbol] Material Symbols のアイコン名（リガチャ）
  # @param filled [Boolean] true で FILL 1 修飾クラスを付与
  # @param html_options [Hash] 追加 HTML 属性。:class は基底クラスに連結、:aria は aria-hidden を上書きしない
  # @return [ActiveSupport::SafeBuffer] span 要素
  def icon(name, filled: false, **html_options); end
end
```
- Preconditions: `name` は空でない文字列 / シンボル
- Postconditions: 出力要素は常に `material-symbols-outlined` クラスと `aria-hidden="true"` を持つ
- Invariants: 入力に関わらず出力は HTML エスケープ済み

**Implementation Notes**
- Integration: Rails 既定の `helper :all` により全ビューで利用可能。`ApplicationHelper` は変更しない
- Validation: DesignTokensHelperTest（`ActionView::TestCase`）で出力を `assert_dom_equal` / 部分一致で検証
- Risks: `name` が nil / 空 → `ArgumentError` を送出（開発時に即検知、Error Handling 参照）

### Layout Layer

#### layouts/_tailwind.html.erb

| Field | Detail |
|-------|--------|
| Intent | Tailwind CDN を読み込み、トークン由来の `tailwind.config` を出力する |
| Requirements | 1.3, 1.4, 2.4, 3.2, 7.1, 7.5 |

**Contracts**: [x] State

```erb
<script src="https://cdn.tailwindcss.com?plugins=forms,container-queries"></script>
<script id="tailwind-config">
  tailwind.config = {
    darkMode: "class",
    theme: { extend: <%= tailwind_theme_extend_json %> },
  };
</script>
```
- `darkMode: "class"` の文字列リテラル・`script#tailwind-config` を維持（既存テスト互換）

#### layouts/_fonts.html.erb

| Field | Detail |
|-------|--------|
| Intent | Google Fonts の preconnect / stylesheet と Material Symbols 共通 CSS を出力する |
| Requirements | 4.4, 5.1, 5.2, 5.3 |

**Contracts**: [x] State
- preconnect: `fonts.googleapis.com`, `fonts.gstatic.com`（crossorigin）
- Noto Sans JP 400;500;700 + Plus Jakarta Sans 400;500;600;700;800（`display=swap`）
- Material Symbols Outlined `wght,FILL@100..700,0..1`（`display=block`：リガチャ文字の一瞬の露出を防ぐ Google 推奨設定）
- `<style>`:
  - `.material-symbols-outlined { font-variation-settings: "FILL" 0, "wght" 400, "GRAD" 0, "opsz" 24; }`
  - `.material-symbols-outlined.icon-filled { font-variation-settings: "FILL" 1, "wght" 400, "GRAD" 0, "opsz" 24; }`

#### layouts/application.html.erb

| Field | Detail |
|-------|--------|
| Intent | `<head>` を partial で合成し、`<body>` にトークンクラスを適用する |
| Requirements | 4.5, 6.4, 7.1, 7.2 |

- `<html class="light" lang="ja">`、charset、viewport、title、`csrf_meta_tags`、`csp_meta_tag` を維持
- `<%= render "layouts/tailwind" %>`、`<%= render "layouts/fonts" %>`
- `<body class="font-sans bg-surface text-on-surface antialiased">`（`font-sans` はトークンで Noto Sans JP 優先に上書き済み。`font-body` と同値のため body には既存互換の `font-sans` のみを付与し、クラス重複を避ける）

### View Layer（Home）

home partials は構造・`data-testid` を変えず、クラスのみ置換する。

| 旧クラス | 新クラス（トークン） | 適用箇所 |
|----------|---------------------|----------|
| `bg-white`（main） | `bg-surface` | index `home-root` |
| `border-slate-200` | `border-outline-variant` | header / actions / bottom_nav |
| `text-slate-800` | `text-on-surface` | 見出し h2 |
| `text-slate-700` | `text-on-surface` | アクションボタン |
| `text-slate-600` | `text-on-surface-variant` | 補助テキスト・非アクティブアイコン |
| `bg-white`（nav） | `bg-surface-container-lowest` | bottom_nav |
| `bg-primary/10` | `bg-primary-fixed` | サマリー（在庫あり） |
| `bg-secondary/10` | `bg-secondary-container` | サマリー（要補充） |
| `font-display` | `font-headline` | h1 / h2 |
| `rounded-lg`（カード・ボタン） | `rounded-xl` | summary / actions（FIX のカード角丸に準拠） |
| `<span class="material-symbols-outlined">x</span>` | `<%= icon "x", ... %>` | 全アイコン（nav のアクティブは `filled: true`） |

アクションボタンには `bg-surface-container-lowest` を、ヘッダーの通知ボタンには `rounded-full` を付与する。

## Data Models

永続データは持たない。トークンはプロセス内の frozen 定数。

### Data Contracts & Integration
`tailwind_theme_extend_json` の出力スキーマ（Tailwind `theme.extend` サブセット）:

```json
{
  "colors": { "<role>": "#rrggbb", "...": "..." },
  "borderRadius": { "DEFAULT": "0.25rem", "lg": "0.5rem", "xl": "0.75rem", "full": "9999px" },
  "fontFamily": { "sans": ["Noto Sans JP", "sans-serif"], "...": ["..."] }
}
```
- Tailwind CDN は `fontFamily` 配列の各要素を CSS の `font-family` に連結する。空白を含む名前は Tailwind 側でクォートされないため、ファミリ名は `"Noto Sans JP"` のままでも CSS 上有効（スペース含有の識別子列として解釈される）。既存実装の `'"Noto Sans JP"'` 形式との差分は視覚上なし。

## Error Handling

### Error Strategy
- サーバ側でのランタイムエラーは発生させない設計（定数参照と文字列生成のみ）。
- 開発者の誤用（`icon(nil)` / `icon("")`）は `ArgumentError` で即時に失敗させる（fail fast）。

### Error Categories and Responses
| 事象 | 分類 | 応答 |
|------|------|------|
| `icon` に空名 | 開発者エラー | `ArgumentError`（テストで検出） |
| `icon` 名に HTML 特殊文字 | 入力異常 | エスケープして出力（XSS 防止） |
| トークン値に `</script>` 等 | 設定異常 | `json_escape` で `</script>` に変換、脱出しない |
| Tailwind CDN 取得失敗 | 外部障害 | ユーティリティ未適用だが 200 応答・テキスト可読（ブラウザ既定スタイル） |
| Google Fonts 取得失敗 | 外部障害 | `sans-serif` フォールバックで本文可読。アイコンはリガチャ文字列が表示されるが `aria-hidden` のため読み上げ影響なし |
| トークン定数の破壊的変更 | 実行時異常 | frozen のため `FrozenError` |

### Monitoring
追加の監視は不要。既存の Rails ログで ERROR が出ないことを確認する。

## Testing Strategy

- **Unit（`test/lib/design_tokens_test.rb`）**
  1. COLORS が 47 件で、全キーが FIX HTML と一致（主要キーの存在を検証）
  2. primary / secondary / surface / on-surface-variant の値
  3. 全値が `/\A#[0-9a-f]{6}\z/`
  4. BORDER_RADIUS の 4 値
  5. FONT_FAMILY の順序（sans/body 先頭 Noto、headline/label は Jakarta → Noto、全て末尾 sans-serif、display == headline）
  6. 全定数・theme_extend が frozen
- **Helper（`test/helpers/design_tokens_helper_test.rb`）**
  1. `tailwind_theme_extend_json` が JSON としてパース可能で theme_extend と等価
  2. `<` を含む値が `<` にエスケープされる（スタブで検証）
  3. `icon` 基本出力（クラス・aria-hidden・テキスト）
  4. `filled: true` で `icon-filled`
  5. `class:` 追加、その他属性の透過
  6. 特殊文字のエスケープ、空名で ArgumentError
- **Request（`test/controllers/home_controller_test.rb` 追記）**
  1. 既存 13 件を維持
  2. レスポンスに `"on-surface-variant":"#43474e"` と `"borderRadius"` / `"headline"` が含まれる
  3. `<body>` が `bg-surface` / `text-on-surface` / `font-sans` を持つ
  4. Material Symbols 共通 CSS（`icon-filled`）がレスポンスに含まれる
  5. ホーム内の全 `.material-symbols-outlined` が `aria-hidden="true"` を持つ
  6. 見出しに `font-headline` が使われる
- **Static scan（`test/views/home_token_usage_test.rb`）**
  1. `app/views/home/**/*.erb` にグレー系既定パレット（`slate|gray|zinc|neutral|stone`）の色クラスが無い
  2. `(text|bg|border)-(white|black)` が無い
  3. 任意値色 `-[#` が無い
  4. 素の `material-symbols-outlined` 文字列が無い（`icon` ヘルパ経由のみ）

- **Manual DoD**: 375px / 1280px で崩れ無し、アクティブナビのアイコンが塗りつぶし表示、コンソールエラー無し。

## Security Considerations
- JSON の script 埋め込みは `ERB::Util.json_escape` で `<`, `>`, `&`, U+2028/2029 をエスケープ。値は静的だが、将来トークンが外部入力（設定画面等）由来になっても安全。
- `icon` は `tag.span` の自動エスケープを利用し、`raw` / `html_safe` をユーザー由来値に適用しない。
- 外部 CDN（Tailwind / Google Fonts）への依存は TICKET-001 と同一で増加なし。SRI は Play CDN が動的生成のため適用不可（既知の制約、ビルド統合時に解消）。

## Accessibility
- 装飾アイコンは `aria-hidden="true"` とし、リガチャ文字列（`notifications` など）の読み上げを防ぐ。意味を持つボタンは既存どおり `aria-label`（通知）または可視テキスト（ナビ・アクション）でラベル付けする。
- 色コントラスト: `on-surface`(#1c1c18) / `surface`(#fcf9f3) ≈ 16:1、`on-surface-variant`(#43474e) / `surface` ≈ 9:1、`primary`(#335278) / `primary-fixed`(#d3e3ff) ≈ 6:1、`secondary`(#48654c) / `secondary-container`(#c7e8c8) ≈ 4.9:1 で、いずれも WCAG AA（4.5:1）を満たす。
- 状態（アクティブタブ）は色だけでなく `aria-current="page"` と塗りつぶしアイコンで表現する。

## Performance & Scalability
- トークンはプロセス内定数で、リクエスト毎のファイル I/O なし。JSON 生成は 1 リクエスト 1 回・数 KB。
- 追加 HTTP リクエストなし（フォント / CDN の本数は不変）。インライン config が約 2KB 増加するのみ。
- Material Symbols を `display=block` にすることでアイコン領域のレイアウトシフト（リガチャ文字幅→アイコン幅）を抑制。

## Migration Strategy
- `font-display` は互換エイリアスとして残し、新規コードは `font-headline` を使う旨を steering に追記する。
- 既存クラス名 `primary` / `secondary` / `font-sans` は値・名前とも維持するため、並行チケットへの破壊的影響はない。
