# Research & Gap Analysis — stock-list-layout

## Summary

- **対象**: 備蓄一覧画面（`/stocks`）の骨格。FIX HTML `docs/ui/stock-list-fixed.html` を厳守。
- **既存資産**: TICKET-001 で `application.html.erb`（Tailwind CDN / Google Fonts / Material Symbols 読込）、`HomeController` + `home/` partial 分割、`data-testid` によるテスト方針、Minitest 統合テストが確立済み。
- **ギャップ**: stocks 系ルート・コントローラ・view・テストが未存在。モデル（Stock 等）も未存在（TICKET-021 で並行作業中）。
- **最大の制約**: 並行作業との衝突回避のため `layouts/` `home/` `db/` `app/models/` を触れない。これにより (1) ページタイトルの切替、(2) FIX HTML のデザイントークン（`surface` 系カラー等）の Tailwind config 登録、の 2 点を本チケット内で完結できない。
- **推奨アプローチ**: Option B（新規コンポーネント作成）。`StocksController#index` + `stocks/` partial 群を新設し、既存レイアウトをそのまま使用する。

## Requirement-to-Asset Map

| Req | 必要な技術要素 | 既存資産 | ギャップ |
|-----|----------------|----------|----------|
| 1 | `resources :stocks, only: :index`、`StocksController#index` | `config/routes.rb`（root / up のみ） | Missing: ルート・コントローラ |
| 2 | `stocks/index` + partial 群、`data-testid` | `home/` の partial 分割パターン | Missing: view 一式 |
| 2.6 | FIX `<body>` クラスの適用 | layout の `<body class="font-sans">` は共有 | Constraint: layout 不可触 → 最外殻ラッパーに付与 |
| 2.7 | タイトル「備蓄一覧 - 在庫番」 | layout がタイトルを `在庫番 - ホーム` でハードコード | Constraint: layout 不可触 → `content_for(:title)` のみ用意し、反映は後続 |
| 3–5, 8 | ヘッダー / 検索 / チップ / FAB / ボトムナビ | `home/_bottom_nav`（項目・見た目が FIX 一覧と異なる） | Missing: stocks 用 partial。home の nav は再利用不可（FIX 差異・home 不可触） |
| 6 | カード partial、ダックタイピング | なし | Missing。モデル未定のためローカル変数インターフェースで定義 |
| 7 | 空状態 partial | なし | Missing（磨き込みは TICKET-018） |
| 9 | a11y / perf / security | ERB 既定エスケープ、CSP 無効（initializer 全コメントアウト） | インライン `<style>` は CSP 無効下で許容 |
| 11 | 統合テスト + view テスト | `test/controllers/home_controller_test.rb` | Missing: stocks テスト。`ActionView::TestCase` は未使用だが Rails 標準で利用可 |

### 既存コンベンション（抽出）

- コントローラは副作用なし・最小実装。view は `render "partial"` で合成。
- 各ブロックの最外殻に `data-testid="<screen>-<block>"` を付与し、テストは `assert_select` で検証。
- アイコンは `<span class="material-symbols-outlined">`。
- テストは `ActionDispatch::IntegrationTest`、fixture なし、DB 非依存。

### 統合面

- **Layout**: `application.html.erb` を共有。`<head>` に Tailwind CDN と `primary`/`secondary` のみの config。`yield(:title)` 非対応。
- **Tailwind トークン**: FIX HTML は `surface`, `on-surface`, `surface-container-lowest`, `primary-container`, `error-container` 等の Material 3 系トークンを多用。現行 config には未登録 → TICKET-002 で登録予定。
- **Routes**: `root "home#index"`, `get "up"`。

## Implementation Approach Options

### Option A: 既存コンポーネントの拡張（home の partial を共通化して流用）
- `home/_bottom_nav` を `shared/` に移し両画面で共用。
- ✅ 重複が減る / ❌ home 不可触の制約に違反、FIX 間で nav の項目・見た目が異なるため共通化は時期尚早。**不採用**。

### Option B: 新規コンポーネント作成（推奨）
- `StocksController#index`、`stocks/index.html.erb`、`stocks/_header` `_search_bar` `_category_chips` `_stock_card` `_empty_state` `_fab` `_bottom_nav` を新設。
- ✅ 並行作業と衝突しない / ✅ partial 境界が後続チケット（006/007/018）と 1:1 対応 / ❌ ボトムナビが home と二重管理（TICKET-004 / 023 で共通化検討）。

### Option C: 画面専用レイアウト `layouts/stocks.html.erb` を新設
- タイトルや `<body>` クラスを FIX どおりにできる。
- ❌ `<head>`（Tailwind config・フォント）を複製することになり、TICKET-002 のトークン化と二重管理・乖離のリスクが大きい。**不採用**。

## Design Decisions（引き継ぎ事項）

### Decision 1: レイアウトは変更しない
- タイトルは `content_for :title, "備蓄一覧 - 在庫番"` を view 側で宣言するに留める。layout が `content_for?(:title) ? yield(:title) : "在庫番 - ホーム"` に対応すれば即反映（1 行変更、TICKET-002 マージ後のフォローアップとして提案）。
- FIX `<body>` のクラス（`bg-surface text-on-surface font-body antialiased min-h-screen flex flex-col relative pb-28`）は画面最外殻 `<div data-testid="stock-list-root">` に付与。

### Decision 2: FIX のトークンクラスはそのまま記述する
- `bg-surface-container-lowest` 等は TICKET-002 でトークン登録されるまで未適用（色が付かない）となるが、FIX 厳守ルールと TICKET-002 の責務分離を優先し、クラス名は改変しない。任意値（`bg-[#ffffff]`）への置換や view 内での `tailwind.config` 上書きは、トークン一元化方針（tech.md）に反するため行わない。

### Decision 3: `md:hidden` は適用しない
- FIX `<body>` の `md:hidden` はモバイルモックアップ用の指定で、そのまま適用すると 768px 以上で画面全体が消える。product.md の「PC でも崩れない表示」に反するため除外し、home と同じ `max-w-md mx-auto` で中央寄せする（Req 9.6）。

### Decision 4: カードはダックタイピングのローカル変数で受ける
- モデルが未定（TICKET-021）のため、partial は `stock` ローカルに対し `name` / `location_name` / `image_url` / `remaining_label` / `expiry_label` の 5 メソッドのみを要求する。コントローラは空配列を渡し、カード描画は view テストでテスト用 `Struct` を使って検証する。

### Decision 5: 見えない操作要素の扱い
- 全面リンクは FIX どおり `<a class="absolute inset-0">` で実装し、`aria-label="<品名>の詳細"` を付与。詳細ルートは未実装（TICKET-006）のため `url` ローカル未指定時は `href="#"`。
- 「使った」は `type="button"` + `data-stock-action="use"`（非同期連携のフック）。

## Complexity & Risk

- **Effort**: S（1–3 日）— 静的 view と単一アクションのみ。
- **Risk**: Low — 既存パターンの踏襲。外部依存の追加なし。

## Risks & Mitigations

| リスク | 影響 | 緩和策 |
|--------|------|--------|
| TICKET-002 マージまでトークン系クラスが未適用 | 見た目が FIX と一致しない期間が生じる | PR で依存関係を明示。クラス名は FIX と一致させ、TICKET-002 マージで自動的に一致 |
| タイトルが「在庫番 - ホーム」のまま | タブ表示の誤り | `content_for(:title)` を用意済み。layout 1 行変更をフォローアップ提案 |
| ボトムナビの home / stocks 二重管理 | 将来の不整合 | 共通化は TICKET-004 / 023 で検討する旨を design に記録 |
| FIX のサンプル画像 URL（外部 googleusercontent） | 外部依存・プライバシー | 骨格ではサンプル画像を埋め込まない。`image_url` が nil のときは同サイズのプレースホルダ枠を描画 |

## Research Needed（設計フェーズで確定）

- カードの `stock` インターフェースのメソッド名（→ Decision 4 で確定）
- 空状態の暫定文言（→ design で確定、磨き込みは TICKET-018）

## References

- `docs/ui/stock-list-fixed.html`
- `.kiro/specs/home-layout/`（TICKET-001 の分解方針）
- Rails Guides: Layouts and Rendering（`content_for`, collection rendering）, Testing（`ActionView::TestCase`）

## Design Review（validate-design 結果）

**判定: GO**

| # | 観点 | 指摘 | 対応 |
|---|------|------|------|
| 1 | 要件整合 | Req 2.7（タイトル）は layout 不可触のため実表示に反映されない | `content_for` 提供までを本チケットの完了条件とし、layout 1 行変更をフォローアップとして design / PR に明記（許容） |
| 2 | 視覚忠実度 | FIX の `fixed` 要素（FAB / nav）は PC 幅で画面端に配置される | FIX 厳守を優先し変更しない。PC 最適化は TICKET-024 |
| 3 | テスト容易性 | コントローラが空配列のみのため、カード描画経路が統合テストで通らない | `ActionView::TestCase` で `stocks/index` を `@stocks` 2 件で描画するテスト（V6）を追加済み |

強み: partial 境界が後続チケット（006 / 007 / 018）と 1:1 対応、モデル非依存インターフェースで TICKET-021 と独立に進行可能。
