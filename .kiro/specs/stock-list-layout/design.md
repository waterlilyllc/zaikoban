# Technical Design — stock-list-layout

## Overview

本設計は、在庫番（Zaikoban）の備蓄一覧画面（`/stocks`）の骨格を Rails 7.1 + ERB + Tailwind CSS（CDN）で構築するための技術設計を定義する。実装基準は `docs/ui/stock-list-fixed.html`（FIX HTML）であり、その DOM 構造・クラス・文言を partial 単位に分解して移植する。

**Purpose**: 備蓄一覧の骨格（ヘッダー / 検索バー / カテゴリチップ / リストコンテナ / カード / 空状態 / FAB / ボトムナビ）を、後続チケットが partial 単位で拡張できる形で提供する。
**Users**: 家庭の備蓄を管理するエンドユーザー（スマホ主用）。
**Impact**: `config/routes.rb` に 1 行追加し、`StocksController` と `app/views/stocks/` を新設する。home・DB・モデルは変更しない。共通レイアウトは `<title>` のページ別対応 1 行のみ変更する。配色・フォント・アイコンは TICKET-002 の `DesignTokens` / `icon` ヘルパに従う。

### Goals
- `GET /stocks` が 200 で FIX 準拠の骨格を返す
- カードを `stocks/_stock_card` partial に分離し、モデル非依存のインターフェースで描画できる
- 0 件時は空状態ブロック、1 件以上はカード群を出し分ける
- アクセシビリティ（ランドマーク・アクセシブルネーム・`aria-pressed` / `aria-current`）を骨格段階から担保する

### Non-Goals
- カード詳細の表示ロジック・詳細画面（TICKET-006）
- 検索・カテゴリ絞り込みの挙動（TICKET-007）
- 空状態 UI の磨き込み（TICKET-018）
- ホームからの導線（TICKET-004）
- デザイントークンの追加・変更（TICKET-002 で導入済みのものを使用するのみ）
- Stock / Item / Location モデル（TICKET-021）
- 「使った」の非同期処理（Turbo / Stimulus / API）
- 共通レイアウトの `<title>` 以外の変更

## Architecture

### Existing Architecture Analysis

- `application.html.erb` は全画面共通。Tailwind CDN と `primary` / `secondary` のみの inline config、Google Fonts（Noto Sans JP / Plus Jakarta Sans / Material Symbols）を読み込む。`<title>` は「在庫番 - ホーム」固定、`<body class="font-sans">`。
- `HomeController#index` は空アクション、`home/index.html.erb` が partial を `render "header"` 形式で合成するパターン。
- テストは `ActionDispatch::IntegrationTest` + `data-testid`。
- CSP initializer は無効（全行コメントアウト）。

### Architecture Pattern & Boundary Map

採択パターン: Rails 標準 Server-Rendered MVC + ERB partial composition（research.md Option B）。

```mermaid
graph TB
    Browser[Browser]
    Router[Rails Router]
    StocksCtl[StocksController index]
    Layout[layouts application title のみ content_for 対応]
    Index[stocks index]
    Header[stocks _header]
    Search[stocks _search_bar]
    Chips[stocks _category_chips]
    Card[stocks _stock_card]
    Empty[stocks _empty_state]
    Fab[stocks _fab]
    Nav[stocks _bottom_nav]

    Browser -->|GET /stocks| Router
    Router --> StocksCtl
    StocksCtl -->|@stocks 空配列| Index
    Layout -->|yield| Index
    Index --> Header
    Index --> Search
    Index --> Chips
    Index -->|collection 1件以上| Card
    Index -->|0件| Empty
    Index --> Fab
    Index --> Nav
```

**Architecture Integration**:
- Selected pattern: MVC + partial composition。FIX HTML のブロック境界と後続チケットの責務境界を partial 境界に一致させる。
- Domain/feature boundaries: `stocks/` 配下に閉じる。home には依存しない。共通レイアウトは `<title>` 行のみ変更。
- Existing patterns preserved: 空アクションに近い skinny controller、`data-testid`、`render "partial"` 記法。
- New components rationale: 備蓄一覧固有の view 群は既存に存在しないため新設。ボトムナビは FIX 間で項目が異なり、home 不可触のため stocks 専用で作成（共通化は TICKET-004 / 023 で検討）。
- Steering compliance: structure.md の「画面単位でコントローラと view を対応、共通 UI は partial に抽出」、tech.md の Tailwind CDN / Material Symbols、product.md のモバイルファースト・空状態重視に準拠。

### Technology Stack

| Layer | Choice / Version | Role in Feature | Notes |
|-------|------------------|-----------------|-------|
| Frontend | Tailwind CSS CDN + `DesignTokens`（TICKET-002） | トークン由来のユーティリティクラス | `lib/design_tokens.rb` → `layouts/_tailwind` で theme.extend に注入 |
| Frontend | `DesignTokensHelper#icon` | アイコン描画 | `aria-hidden` 自動付与、`filled:` で `icon-filled` |
| Frontend | Material Symbols Outlined（既存） | アイコン | `aria-hidden="true"` で装飾扱い |
| Backend | Rails 7.1.5 / Ruby 3.2.8 | ルーティング・描画 | 既存 |
| Template | ERB、`content_for`、collection rendering | 合成 | 標準機能 |
| Testing | Minitest（`ActionDispatch::IntegrationTest`, `ActionView::TestCase`） | 統合 / view テスト | gem 追加なし |

## System Flows

単一の同期 GET のみ。分岐は「`@stocks` が空か否か」の 1 点。

```mermaid
flowchart TD
    A[GET /stocks] --> B[StocksController index: @stocks = 空配列]
    B --> C[stocks index 描画]
    C --> D{@stocks.any?}
    D -->|yes| E[render partial stock_card collection]
    D -->|no| F[render empty_state]
```

## Requirements Traceability

| Req | Summary | Components | Interfaces |
|-----|---------|------------|------------|
| 1.1–1.5 | ルート / 200 / `stocks_path` / 既存ルート維持 / index 限定 | Routes, StocksController | `resources :stocks, only: :index` |
| 1.6 | DB 非アクセス | StocksController | `@stocks = []` |
| 2.1–2.4 | ブロック順・partial 分割・testid・FIX クラス厳守 | stocks/index + 各 partial | `render` |
| 2.5 | layout は title 1 行のみ変更 | application layout | `content_for?(:title) ? yield(:title) : "在庫番 - ホーム"` |
| 2.6 | `<body>` クラスを最外殻へ | stocks/index | `div[data-testid=stock-list-root]` |
| 2.7–2.8 | ページ別タイトル / 既定タイトル | stocks/index, application layout | `content_for :title` |
| 12.1–12.5 | トークン順守 | stocks/* 全 partial | `DesignTokens` クラス、`icon` ヘルパ、`ViewTokenUsage` 静的検査 |
| 3.1–3.4 | ヘッダー | stocks/_header | — |
| 4.1–4.4 | 検索バー | stocks/_search_bar | `role="search"`, `aria-label` |
| 5.1–5.5 | カテゴリチップ | stocks/_category_chips | `aria-pressed`, `.hide-scrollbar` |
| 6.1–6.8 | リスト / カード | stocks/index, stocks/_stock_card | Stock card locals |
| 7.1–7.5 | 空状態 | stocks/index, stocks/_empty_state | 条件分岐 |
| 8.1–8.5 | FAB / ボトムナビ | stocks/_fab, stocks/_bottom_nav | `aria-current`, `root_path`, `stocks_path` |
| 9.1–9.2 | a11y / button type | 全 partial | `aria-hidden`, `aria-label`, `type` |
| 9.3 | コレクション描画 | stocks/index | `render partial:, collection:` |
| 9.4 | エスケープ | stocks/_stock_card | ERB `<%= %>` |
| 9.5–9.6 | 375px / 768px 以上 | stocks/index | `max-w-md mx-auto`、`md:hidden` 不採用 |
| 10.1–10.3 | スコープ境界 | — | 差分確認 |
| 11.1–11.4 | テスト | StocksControllerTest, StocksViewTest | `assert_select` |

## Components and Interfaces

### 概要

| Component | Layer | Intent | Req | Contracts |
|-----------|-------|--------|-----|-----------|
| Routes | Routing | `/stocks` → `stocks#index` | 1.1–1.5 | State |
| StocksController | Controller | 一覧描画、空コレクション供給 | 1.2, 1.6 | Service |
| stocks/index.html.erb | View | 最外殻・タイトル・partial 合成・出し分け | 2.x, 6.1, 6.2, 7.1, 7.2, 9.3, 9.6 | View locals（`@stocks`） |
| stocks/_header | Partial | 戻る + 見出し「備蓄」 | 3.x | なし |
| stocks/_search_bar | Partial | 検索入力（静的） | 4.x | なし |
| stocks/_category_chips | Partial | カテゴリチップ（静的） | 5.x | なし |
| stocks/_stock_card | Partial | 備蓄 1 件のカード | 6.3–6.8 | Stock card locals |
| stocks/_empty_state | Partial | 0 件時の暫定 UI | 7.3–7.5 | なし |
| stocks/_fab | Partial | 追加ボタン | 8.1 | なし |
| stocks/_bottom_nav | Partial | ボトムナビ | 8.2–8.5 | なし |

### Routing

```ruby
Rails.application.routes.draw do
  root "home#index"
  resources :stocks, only: :index
  get "up" => "rails/health#show", as: :rails_health_check
end
```
- 1 行追加のみ。`only: :index` で他アクションのルートを生成しない（Req 1.5）。

### Controller

#### StocksController

```ruby
class StocksController < ApplicationController
  # GET /stocks
  # @stocks: Enumerable<#name, #location_name, #image_url, #remaining_label, #expiry_label>
  def index
    @stocks = []
  end
end
```
- Preconditions: なし（認証は MVP 範囲外）
- Postconditions: `stocks/index` を 200 で描画
- Invariants: DB アクセス・副作用なし（Req 1.6）。TICKET-021 / 006 で `@stocks` の供給元をモデル（または presenter）に差し替える。

### View

#### stocks/index.html.erb

**Responsibilities**
- `content_for :title, "備蓄一覧 - 在庫番"`（Req 2.7）
- 画面専用スタイル（`.hide-scrollbar`）を `<style>` で定義（FIX と同一 CSS。CSP 無効下で許容、CSP 有効化時は `application.css` へ移設）
- 最外殻 `<div data-testid="stock-list-root" class="bg-surface text-on-surface font-body antialiased min-h-screen min-h-[max(884px,100dvh)] flex flex-col relative pb-28 max-w-md mx-auto">`
  - FIX `<body>` クラスから `md:hidden` を除外し、`max-w-md mx-auto` を追加（research.md Decision 3）
  - FIX の `body { min-height: max(884px, 100dvh) }` は任意値クラス `min-h-[max(884px,100dvh)]` で再現
- 合成順: `_header` → `_search_bar` → `_category_chips` → `<main data-testid="stock-list">` → `_fab` → `_bottom_nav`
- `<main>` 内: `@stocks.any?` なら `render partial: "stock_card", collection: @stocks, as: :stock`、そうでなければ `render "empty_state"`

#### stocks/_stock_card.html.erb

##### Interface（ローカル変数）

| Local | 型 / 契約 | 必須 | 用途 |
|-------|-----------|------|------|
| `stock` | `#name` → String（品名） | ✓ | 見出し、リンクの `aria-label` |
| | `#location_name` → String（保管場所） | ✓ | `kitchen` アイコン横の文言 |
| | `#image_url` → String or nil | ✓ | nil 時はプレースホルダ枠 |
| | `#remaining_label` → String（例「1/4」） | ✓ | 残量 |
| | `#expiry_label` → String or nil（例「残り2日」） | ✓ | nil 時は期限バッジ非表示 |
| `url` | String or nil | – | 詳細 URL。未指定時は `"#"`（TICKET-006 で詳細ルートを渡す） |

- モデル非依存（ダックタイピング）。TICKET-021 / 006 ではモデルにメソッドを生やすか presenter で適合させる。
- 保管場所アイコンは FIX どおり `kitchen` 固定（場所別アイコンは TICKET-006）。

##### DOM 契約
- `<article data-testid="stock-card" class="(FIX と同一)">`
- 全面リンク `<a data-testid="stock-card-link" class="absolute inset-0 z-0 rounded-2xl" href="<url>" aria-label="<name>の詳細">`
- 画像: `<img alt="" ...>`（装飾、品名は見出しで提供）/ nil 時は同サイズ `<div aria-hidden="true">`
- 見出し `<h2>` に品名、`chevron_right`・`kitchen` アイコンは `aria-hidden="true"`
- 内容ブロックは `pointer-events-none`（FIX）でタップが全面リンクへ透過
- 「使った」: `<div class="mt-1 relative z-10"><button type="button" data-testid="stock-card-use-button" data-stock-action="use">使った</button></div>`（z-10 でリンクより前面、Req 6.6）

#### stocks/_header.html.erb
- `<header data-testid="stock-list-header">`（FIX クラス）
- 戻る: FIX の `<button>` を、遷移先が確定している `<a href="<root_path>" aria-label="戻る">` に置換（クラスは同一）。アイコン `arrow_back` は `aria-hidden`。
- 見出し `<h1>備蓄</h1>`、右側スペーサ `<div class="w-10">`。

#### stocks/_search_bar.html.erb
- 外側 `<div data-testid="stock-list-search" role="search" class="px-4 pt-4 pb-2">`
- `<input type="text" name="q" aria-label="備蓄を検索" placeholder="何を探しますか？" autocomplete="off">`（FIX クラス）
- `<form>` は置かない（送信処理は TICKET-007。Enter 押下による意図しない遷移を防ぐ）

#### stocks/_category_chips.html.erb
- `<div data-testid="stock-list-categories" class="flex overflow-x-auto hide-scrollbar ...">`
- `CATEGORIES = %w[すべて 食品 日用品 飲料 防災]` 相当をローカルで定義し、選択中（index 0）に FIX 選択クラス + `aria-pressed="true"`、他は非選択クラス + `aria-pressed="false"`。いずれも `type="button"`。
- カテゴリのマスタ化・選択状態の受け渡しは TICKET-007。

#### stocks/_empty_state.html.erb
- `<section data-testid="stock-list-empty" class="bg-surface-container-lowest rounded-2xl p-8 flex flex-col items-center gap-3 text-center">`
- アイコン `inventory_2`（`aria-hidden`）、文言「まだ備蓄が登録されていません」、補足「右下の＋ボタンから追加できます」。
- FIX に空状態のデザインが無いため、カードと同じトークン（背景・角丸）で暫定配置。磨き込みは TICKET-018。

#### stocks/_fab.html.erb
- `<button type="button" data-testid="stock-list-fab" aria-label="備蓄を追加" class="(FIX と同一)">`、アイコン `add` は `aria-hidden`。
- 追加画面遷移は後続チケット。

#### stocks/_bottom_nav.html.erb
- `<nav data-testid="stock-list-bottom-nav" aria-label="メインナビゲーション" class="(FIX と同一)">`
- ホーム: `href=root_path`、備蓄一覧: `href=stocks_path` + `aria-current="page"` + FIX 選択クラス、履歴・設定: 遷移先未定のため `href` を持たない `<a>`（フォーカス対象外のプレースホルダ。FIX の見た目は維持）
- アイコンは `aria-hidden`、ラベルは可視テキスト。

## Design Tokens 適用方針

- 色: `DesignTokens::COLORS` のロール名クラスのみ使用（FIX の hex との対応表は research.md Addendum）。`dark:` 系は dark トークンが未定義のため付与しない。
- フォント: 見出し `font-headline`、ナビのラベル `font-label`、本文は layout の `font-sans`（= `font-body`）を継承。
- アイコン: すべて `icon "name", filled:, class:`。直書きの `material-symbols-outlined` / `font-variation-settings` は禁止。
- サイズ・影: 同等の標準スケールがあれば置換（`w-14`, `text-2xl`, `tracking-wider`）。無いもの（`text-[10px]` 等、`shadow-[...]`）は任意値を許容。
- 検査: `test/support/view_token_usage.rb`（`ViewTokenUsage#define_token_usage_tests`）を `StocksTokenUsageTest` / `HomeTokenUsageTest` で共有。

## Data Models

本チケットでは永続データを扱わない。カードが要求する読み取り専用インターフェース（上記 Stock card locals）のみを定義する。テストでは以下のようなテスト用 `Struct` を用いる。

```ruby
StockCardStub = Struct.new(:name, :location_name, :image_url, :remaining_label, :expiry_label, keyword_init: true)
```

## Error Handling

| カテゴリ | シナリオ | 対応 |
|---|---|---|
| 4xx | `/stocks/1` 等の未定義パス | ルート未定義のため Rails 既定の 404（RoutingError）。変更しない |
| 5xx | partial 不足 / `stock` がインターフェースを満たさない | `ActionView::Template::Error` → 500。テストで検出（全 partial を統合 / view テストで描画） |
| データ | `image_url` nil | プレースホルダ枠を描画（壊れた画像アイコンを出さない） |
| データ | `expiry_label` nil | 期限バッジを描画しない |
| データ | 品名が長い | FIX の `truncate` で 1 行省略、`min-w-0` で横はみ出し防止 |
| データ | 品名に HTML 特殊文字 | ERB 既定エスケープでテキスト表示 |
| 外部 | Tailwind CDN / Fonts 取得失敗 | 意味のある DOM（見出し・ラベル・ボタン文言）で可読性を保つ（home と同方針） |

## Testing Strategy

### Integration（`test/controllers/stocks_controller_test.rb`）
| # | 観点 | Assertion |
|---|------|-----------|
| T1 | ルーティング | `assert_routing "/stocks", controller: "stocks", action: "index"` |
| T2 | 既存ルート維持 / index 限定 | `/` `/up` の routing、`stocks_path == "/stocks"`、`Rails.application.routes` に `stocks#show` 等が無い |
| T3 | 200 応答 | `get stocks_path` → `assert_response :success` |
| T4 | 最外殻 | `stock-list-root` と `bg-surface` / `pb-28` / `max-w-md` クラス、`md:hidden` 不在 |
| T5 | ブロック順 | header / search / categories / list / fab / bottom-nav の存在と出現順 |
| T6 | ヘッダー | `h1` 「備蓄」、戻るリンク `aria-label="戻る"` `href="/"` |
| T7 | 検索 | `[role=search]` 内に placeholder・aria-label 付き input、`form` 無し |
| T8 | チップ | 5 個・順序・`aria-pressed`・`type=button` |
| T9 | 空状態 | 0 件で `stock-list-empty` が `main` 内に出る、`stock-card` 無し |
| T10 | FAB / nav | `aria-label="備蓄を追加"`、nav の aria-label、4 項目、`aria-current` |
| T12 | タイトル | `/stocks` → 「備蓄一覧 - 在庫番」、`/` → 「在庫番 - ホーム」 |
| T13 | トークン順守 | `StocksTokenUsageTest`（任意値の色・フォント、既定パレット、white/black、アイコン直書き、font-variation-settings） |
| T11 | a11y 横断 | 全 `button` に `type`、全 `.material-symbols-outlined` に `aria-hidden="true"` |

### View（`test/views/stocks_view_test.rb`、`ActionView::TestCase`）
| # | 観点 | Assertion |
|---|------|-----------|
| V1 | カード構造 | `render "stocks/stock_card", stock:` → 品名・場所・残量・期限・「使った」 |
| V2 | 全面リンク | `aria-label="牛乳の詳細"`、`url` 未指定で `href="#"`、指定時はその URL |
| V3 | 「使った」 | `type="button"`、`data-stock-action="use"`、親が `z-10` |
| V4 | nil 耐性 | `image_url` nil → `img` 無しでプレースホルダ、`expiry_label` nil → バッジ無し |
| V5 | エスケープ | 品名 `<script>` がテキストとして出力 |
| V6 | 出し分け | `@stocks` に 2 件 → `stocks/index` にカード 2 件、空状態無し |

### TDD サイクル
Red（テスト追加・失敗確認）→ Green（最小実装）→ Refactor を tasks.md の単位で繰り返す。

### Manual Verification（DoD）
- M1: 375px で水平スクロール無し、1280px で中央寄せ表示（Req 9.5, 9.6）
- M2: FIX HTML と目視比較（トークン置換後の配色が FIX と一致すること）

## Security Considerations
- XSS: 文字列は ERB `<%= %>` のみで出力、`html_safe` / `raw` 不使用（Req 9.4）。`aria-label` 内の品名も属性エスケープされる。
- 外部リソース: FIX のサンプル画像（googleusercontent）は埋め込まない。`image_url` は将来 Active Storage 等の自ドメイン URL を想定。
- CSRF: GET のみ。「使った」の非同期実装時（後続）は CSRF トークン送信が必要である旨を記録。
- CSP: 現在無効。有効化時はインライン `<style>` を `application.css` へ移すか nonce を付与。

## Performance & Scalability
- カードは collection rendering（`render partial:, collection:`）で partial 解決を 1 回に抑える（Req 9.3）。
- 画像は 56px 固定サイズで CLS を抑止。件数増加時の `loading="lazy"` 付与は TICKET-006 で検討。
- 現時点では DB アクセス無し。モデル導入後のページング / N+1 対策は TICKET-021 / 006 以降。

## Accessibility
- ランドマーク: `header`, `role=search`, `main`, `nav[aria-label]`
- アクセシブルネーム: 戻る / 検索 / 追加 / カード詳細リンク
- 状態: チップ `aria-pressed`、ナビ `aria-current="page"`
- 装飾アイコンは `aria-hidden="true"`、カード画像は `alt=""`
- タップ領域: FIX の `p-2` / `w-14 h-14` / `py-3` を維持（44px 前後）

## Migration Strategy
- 新規画面のためデータ移行無し。
- layout の `<title>` を `content_for?(:title) ? yield(:title) : "在庫番 - ホーム"` に 1 行変更（TICKET-002 マージ後に本 PR で実施。home は既定値のため影響なし）。

## Supporting References
- `.kiro/specs/stock-list-layout/research.md`
- `docs/ui/stock-list-fixed.html`
- `.kiro/specs/home-layout/design.md`
