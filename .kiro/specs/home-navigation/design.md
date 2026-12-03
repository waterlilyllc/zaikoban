# Technical Design — home-navigation

## Overview

本設計は、在庫番（Zaikoban）のホーム画面から他画面への主要導線（検索・すべて見る・在庫リストへ・カードタップ・FAB）を、実際の `<a href>` リンクとして接続するための技術設計を定義する。遷移先のうち未実装の詳細画面と追加フォームには、最小限のプレースホルダ画面を用意する。検索・絞り込みは、意図をクエリパラメータで一覧画面に渡すところまでとし、その契約を本書で定める。

**Purpose**: ホームを起点に、主要な画面へ迷わず移動できるようにする。
**Users**: エンドユーザー（スマホ主体、キーボード・支援技術の利用者を含む）、後続チケットの開発者（パラメータ契約とプレースホルダの置き換え）。
**Impact**: `config/routes.rb` に `show` / `new` を追加する。`StocksController` にプレースホルダのアクションを追加し、ホームの partial にリンクを追加する。値オブジェクトに `id` を追加し、一覧の FAB をリンクにする。

### Goals
- ホームの 5 種類の導線がすべて 200 を返すページへ遷移する
- リンクの意味（`<a href>`）、アクセシブルな名前、見えるフォーカス枠を備える
- 検索・絞り込みのヒントパラメータの契約を文書化する
- 後続チケットが置き換えやすい、小さなプレースホルダにする

### Non-Goals
- 検索・絞り込みの処理（TICKET-007 / 019）、詳細画面と追加フォームの中身（TICKET-008 / 011）
- レイアウト、`_stock_card.html.erb`、`StockCardPresenter`、`home_dashboard/*` の整形処理の変更
- 主要アクション（使う / 補充 / 買い物）、ボトムナビの「買い物」「設定」、通知ボタンの遷移
- PC 幅での FAB 位置の最適化（TICKET-024）

## Architecture

### Existing Architecture Analysis
- ホームは `HomeDashboard`（presenter）と値オブジェクトを使って描画する。DB クエリは 0 件（TICKET-003 で保証）。
- 一覧（`/stocks`）は TICKET-005 で実装済み。ボトムナビはすでに `root_path` / `stocks_path` へのリンクで、FAB は `button`。
- `stocks_controller_test.rb` は、ルートが `index` のみであることと、FAB が `button` であることを検証している。本チケットでは、この 2 つのテストを新しい仕様に合わせて更新する。

### Architecture Pattern & Boundary Map

```mermaid
graph LR
    Home[Home index]
    Search[stocks index focus search]
    Filter[stocks index filter key]
    List[stocks index]
    Show[stocks show placeholder]
    New[stocks new placeholder]

    Home -->|header search link| Search
    Home -->|section see all| Filter
    Home -->|summary link and bottom nav| List
    Home -->|card tap| Show
    Home -->|FAB| New
    List -->|FAB| New
    Show -->|back link| List
    New -->|back link| List
```

**Architecture Integration**:
- Selected pattern: サーバーレンダリングの通常のリンク遷移（JavaScript なし）。
- Domain/feature boundaries: ルーティング（`config/routes.rb` の 1 行）、`StocksController` のプレースホルダアクション、`app/views/stocks/{show,new,_placeholder}`、ホームの partial、値オブジェクトの `id`。
- Existing patterns preserved: presenter と値オブジェクト、locals で渡す partial、トークンのクラス、`icon` ヘルパ、`content_for :title`。
- New components rationale: プレースホルダ（Req 6）、フォーカス枠ヘルパ（Req 7.2）。
- Steering compliance: tech.md（トークン運用、CDN）、structure.md（presenter、差し替え可能なデータソース）に従う。

### Technology Stack

| Layer | Choice / Version | Role in Feature | Notes |
|-------|------------------|-----------------|-------|
| Routing | Rails 7.1 `resources :stocks, only: %i[index show new]` | 遷移先の確保 | create / update / destroy は公開しない |
| Controller | `StocksController#show` / `#new` | プレースホルダの描画 | 処理なし、DB 参照なし |
| View | ERB + `link_to` + `icon` + トークン | リンクとプレースホルダ | JavaScript なし |
| Helper | `DesignTokensHelper#focus_ring_class` | フォーカス枠の共通クラス | `outline-primary`（トークン色） |
| Testing | Minitest IntegrationTest / ActionView::TestCase | リンク巡回・ルーティング | gem 追加なし |

## System Flows

```mermaid
sequenceDiagram
    participant U as User
    participant H as GET /
    participant S as GET /stocks
    participant D as GET /stocks/:id
    participant N as GET /stocks/new

    U->>H: open home
    H-->>U: links (search, see all x3, list, cards, FAB)
    U->>S: search link (?focus=search) or see all (?filter=...) or list
    S-->>U: 200 stock list (hints ignored until TICKET-007/019)
    U->>D: card tap
    D-->>U: 200 placeholder (back to /stocks)
    U->>N: FAB
    N-->>U: 200 placeholder (back to /stocks)
```

## Requirements Traceability

| Req | Summary | Components | Interfaces | Flows |
|-----|---------|------------|------------|-------|
| 1.1–1.3 | 検索ボタン | `home/_header` | `stocks_path(focus: "search")` | System Flow |
| 1.4 | ヒント付きで 200 | StocksController#index | クエリ契約 | System Flow |
| 2.1–2.4 | すべて見る | `home/_section` + 3 セクション | `stocks_path(filter: key)` | System Flow |
| 2.5 | 絞り込みヒント付きで 200 | StocksController#index | クエリ契約 | — |
| 3.1 | 在庫リストへ | `home/_summary` | `stocks_path` | — |
| 3.2, 3.3 | ボトムナビ | `home/_bottom_nav` | `stocks_path`、`aria-current` | — |
| 4.1, 4.3 | カードのリンク | `_expiring` / `_restock` / `_unstored` | `stock_path(card.id)` | System Flow |
| 4.2 | 識別子 | 値オブジェクト、DemoSource | `#id` | — |
| 4.4 | 詳細プレースホルダ | StocksController#show | `GET /stocks/:id` | System Flow |
| 5.1–5.3 | ホームの FAB | `home/_fab` | `new_stock_path` | System Flow |
| 5.4 | 一覧の FAB | `stocks/_fab` | `new_stock_path` | — |
| 6.1 | ルート制限 | routes | `only: %i[index show new]` | — |
| 6.2–6.7 | プレースホルダ | `stocks/show`, `stocks/new`, `stocks/_placeholder` | `content_for :title` | — |
| 7.1–7.4 | リンクの意味・a11y | 全リンク、`focus_ring_class` | `<a href>` | — |
| 8.1–8.4 | テスト | テスト群 | — | Testing Strategy |
| 9.1–9.6 | スコープ境界 | — | — | — |

## Components and Interfaces

### 概要

| Component | Domain/Layer | Intent | Req Coverage | Key Dependencies | Contracts |
|-----------|--------------|--------|--------------|------------------|-----------|
| routes | Routing | 一覧・詳細・追加のルート | 6.1 | — | State |
| StocksController#show / #new | Controller | プレースホルダの描画 | 4.4, 6.2–6.4 | なし | Service |
| stocks/_placeholder | View | プレースホルダ共通の枠 | 6.2, 6.3, 6.6, 6.7 | icon (P0) | — |
| stocks/show, stocks/new | View | 各プレースホルダ | 6.2, 6.3, 6.5 | _placeholder (P0) | — |
| stocks/_fab | View | 一覧の FAB をリンク化 | 5.4 | routes (P0) | — |
| DesignTokensHelper#focus_ring_class | Helper | フォーカス枠のクラス | 7.2 | — | Service |
| 値オブジェクト `id` | Presenter | カードの識別子 | 4.2 | — | State |
| home partials | View | 各導線 | 1.x, 2.x, 3.x, 4.x, 5.x, 7.x | routes, helper (P0) | — |

### Routing

```ruby
# config/routes.rb（変更は 1 行）
resources :stocks, only: %i[index show new]
```
- `/stocks/new` は `/stocks/:id` より先に解決される（Rails の resources の既定順）。
- `create` / `update` / `destroy` / `edit` は公開しない（後続チケットで必要に応じて追加）。

### Query Parameter Contract（一覧画面へのヒント）

一覧（`GET /stocks`）は、次のヒントを受け取っても **現時点では解釈せず、200 を返す**。解釈は後続チケットで実装する。

| パラメータ | 値 | 意味 | 実装予定 |
|------------|----|------|----------|
| `focus` | `search` | 表示直後に検索欄へフォーカスする（検索を始めたい意図） | TICKET-007 |
| `filter` | `expiring` | 期限が近い在庫だけを表示する（ホームの「期限が近いもの」と同じ条件） | TICKET-019 |
| `filter` | `restock` | 補充が必要な品目だけを表示する（`Item#low_stock?`） | TICKET-019 |
| `filter` | `unstored` | 収納場所が未設定の在庫だけを表示する（しまい待ち） | TICKET-019 |

- 上記以外の値や未知のパラメータは無視する（エラーにしない）。
- 値は文字列定数として `HomeHelper` などに散らさず、ホームの partial から直接 `stocks_path(filter: "expiring")` の形で渡す。セクションのキーは `_expiring` / `_restock` / `_unstored` の各 partial に 1 箇所ずつ置く。

### Controller

#### StocksController#show / #new

```ruby
class StocksController < ApplicationController
  # GET /stocks/:id — 詳細プレースホルダ（TICKET-008 で置き換える）
  def show; end

  # GET /stocks/new — 追加フォームのプレースホルダ（TICKET-011 で置き換える）
  def new; end
end
```
- Preconditions: なし（`params[:id]` は使わない。表示もしない）
- Postconditions: 200 でプレースホルダを返す。DB クエリは 0 件
- Invariants: 副作用なし

### View: Placeholder

#### stocks/_placeholder.html.erb
- locals: `title`（見出し）、`icon_name`（アイコン）
- 構成: ヘッダー（戻るリンク: `stocks_path`、`aria-label="備蓄一覧へ戻る"`、h1 = title）→ 本文（アイコン、「この画面は準備中です」、「備蓄一覧へ戻る」テキストリンク）
- トークンのクラスのみを使用し、任意値の色・フォントは使わない
- ERB コメントで「TICKET-008 / 011 で置き換える」ことを明記する

#### stocks/show.html.erb / stocks/new.html.erb
- `content_for :title, "備蓄詳細 - 在庫番"` / `"備蓄を追加 - 在庫番"`
- `render "placeholder", title: "備蓄詳細", icon_name: "inventory_2"` / `title: "備蓄を追加", icon_name: "add_circle"`

### Helper

#### DesignTokensHelper#focus_ring_class
```ruby
# @return [String] キーボード操作時だけ表示されるフォーカス枠のクラス
FOCUS_RING_CLASSES = "focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary"
def focus_ring_class; end
```
- `focus-visible` を使い、タップ時には枠を出さない。キーボード操作時だけ表示する

### Presenter: 値オブジェクトへの `id` 追加

| Class | 追加メンバー | 意味（デモ） | 実データ化時 |
|-------|--------------|--------------|--------------|
| `ExpiringStock` | `id` (Integer) | 詳細リンク用の識別子 | `Stock#id` |
| `UnstoredStock` | `id` (Integer) | 同上 | `Stock#id` |
| `RestockItem` | `id` (Integer) | 同上 | 詳細画面の対象（Item か Stock か）が TICKET-008 で決まってから対応付ける |

- DemoSource は 1〜5 の固定 id を割り当てる（期限 1, 2／補充 3, 4／しまい待ち 5）。詳細はプレースホルダで DB を見ないため、id は不透明な値でよい。
- 既存のメソッド・整形処理には手を入れない（Programmer C の抽出作業との衝突を避ける）。

### View: Home

| Partial | 変更内容 | リンク先 | アクセシブルな名前 |
|---------|----------|----------|--------------------|
| `_header` | 通知ボタンの左に検索リンク（`icon "search"`）を追加 | `stocks_path(focus: "search")` | `aria-label="備蓄を検索"` |
| `_section` | 見出し行を `flex justify-between` にし、「すべて見る」リンクを追加。locals に `see_all_path` を追加 | 呼び出し側で指定 | `aria-label="#{title}をすべて見る"` |
| `_expiring` / `_restock` / `_unstored` | `li > a(block) > article` に変更。`see_all_path` を渡す | `stock_path(card.id)` / `stocks_path(filter: key)` | カード内テキスト（品名・場所・数量・日数） |
| `_summary` | `dl` の下に「在庫リストへ」リンク（`icon "arrow_forward"`）を追加 | `stocks_path` | 表示テキスト |
| `_bottom_nav` | 「備蓄」を `li > a` にする。ホームは `aria-current="page"` のまま | `stocks_path` | 表示テキスト |
| `_fab`（新規） | 右下に固定の FAB（`bottom-24 right-4 z-40`、`rounded-2xl bg-primary text-on-primary`） | `new_stock_path` | `aria-label="備蓄を追加"` |
| `index` | `_fab` を描画し、`home-root` の下余白を `pb-20` → `pb-40` にする（最後のカードが FAB とボトムナビに隠れないようにする） | — | — |

- すべてのリンクに `focus_ring_class` を付ける。
- カードのリンクの中にボタンやリンクを入れない（Req 7.4）。
- 主要アクション（使う / 補充 / 買い物）、通知、ボトムナビの「買い物」「設定」は変更しない。

## Data Models
永続データの変更はない。値オブジェクトに `id` を 1 つ追加するだけ。

## Error Handling

| 事象 | 応答 |
|------|------|
| `/stocks/:id` に存在しない id や文字列 | プレースホルダは DB を見ないので 200（TICKET-008 で `RecordNotFound` → 404 にする想定） |
| 一覧に未知の `filter` / `focus` | 無視して 200 |
| `/stocks/:id/edit`、`POST /stocks` など | ルートが無いので 404（Rails の既定） |

## Testing Strategy

- **Routing（`test/controllers/stocks_controller_test.rb` 更新）**: stocks のアクションが `index` / `new` / `show` だけであること。`/stocks/new` と `/stocks/1` のルーティング
- **Placeholder（`test/controllers/stocks_placeholder_test.rb`）**: `show` / `new` が 200、タイトル、h1、戻るリンク（`/stocks`）、SQL が 0 件、未知の id でも 200
- **一覧の FAB（`stocks_controller_test.rb` 更新）**: `a[href="/stocks/new"][aria-label="備蓄を追加"]`
- **Helper（`design_tokens_helper_test.rb` 追記）**: `focus_ring_class` が `focus-visible:` 系とトークン色を含む
- **Presenter（既存テスト更新）**: 値オブジェクトが `id` を持つこと、DemoSource の id が 1〜5 で一意であること
- **Home（`test/controllers/home_navigation_test.rb`）**
  - 検索リンク: `href="/stocks?focus=search"`、`aria-label="備蓄を検索"`
  - すべて見る: 3 つの `filter` 値と、それぞれの `aria-label`
  - 在庫リストへ: `href="/stocks"`。ボトムナビの「備蓄」も `/stocks`
  - カード: 5 枚がすべて `/stocks/:id` へのリンクで、品名を含む
  - FAB: `href="/stocks/new"`、`aria-label="備蓄を追加"`
  - ホームの全 `a[href]` を開いて、すべて 200
  - すべてのリンクがフォーカス枠のクラスを持つ
  - リンクの中に `a` / `button` が無い
  - `GET /` の SQL が 0 件のまま（既存テスト）
- **既存テストの更新**: `home_demo_data_test.rb` の「リンクが無い」テストを削除する（このチケットでリンクを追加するため。リンクの検証は `home_navigation_test.rb` に移す）

## Security Considerations
- リンク先はすべてルーティングヘルパで生成し、ユーザー入力を URL に埋め込まない。
- プレースホルダは `params[:id]` を表示も検索もしないので、XSS や列挙の面が増えない。
- create / update / destroy のルートを公開しない（CSRF 対象のエンドポイントは増えない）。

## Accessibility
- 導線はすべて `<a href>`。Enter キーで遷移でき、右クリックや長押しで新しいタブでも開ける。
- アイコンだけのリンク（検索・FAB）には `aria-label` を付ける。「すべて見る」はセクション名を含む `aria-label` で区別する。
- カードのリンクは、カード内のテキストをそのままアクセシブルな名前にする（品名だけでなく日数も伝わる）。
- `focus-visible` のフォーカス枠（`outline-primary`、2px、オフセット 2px）を全リンクに付ける。
- タップ領域: FAB は 56px 四方、検索リンクは `p-2` と 24px のアイコンで 40px 四方。

## Performance & Scalability
- 追加の DB クエリ、JavaScript、外部リソースはない。ホームの HTML がリンク要素の分だけ増える程度。

## Open Questions（後続チケットへの引き継ぎ）
- 詳細画面（TICKET-008）の対象を Item と Stock のどちらにするか。補充カードの `id` の意味はこの決定に従う。
- 戻るリンクの行き先（現在は一覧に固定）。ホームから来た場合にホームへ戻すかどうかは TICKET-008 / 011 で決める。
