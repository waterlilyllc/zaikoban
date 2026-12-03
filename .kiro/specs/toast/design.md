# Technical Design — toast

## Overview

本設計は、Rails の flash（`notice` / `alert`）を画面下部のトーストとして表示する共通 UI 部品を定義する。サーバーサイドで partial を描画し、依存を追加しない小さなインラインスクリプトで「自動非表示・ホバー/フォーカス中の保留・閉じる」を実現する。後続チケットはコントローラで flash を設定するだけで利用できる。

**Purpose**: 操作結果（成功・失敗）を迷わず伝える（product.md「トーストで操作フィードバックを明示」）。
**Users**: 在庫番の利用者（スクリーンリーダー利用者を含む）、TICKET-010 / 017 の実装者。
**Impact**: レイアウトに `render "shared/toasts"` を 1 行追加。新規に helper / partial 2 つ / テストを追加。gem・JS パッケージの追加なし。

### Goals
- flash `notice` / `alert`（文字列・配列）をトーストとして表示する
- 役割に応じた ARIA（status/polite・alert）、閉じるボタン、reduced-motion 対応
- notice は 4 秒で自動非表示（ホバー/フォーカス中は保留）、alert は手動クローズのみ
- デザイントークン・icon ヘルパのみで描画し、トークンスキャンで担保する

### Non-Goals
- 実操作（使う・補充・買い物追加）への配線（TICKET-010 / 017）
- クライアントサイド JS からの動的トースト生成 API（Turbo / fetch 導入時に検討）
- `notice` / `alert` 以外の種類（warning / info）
- Stimulus / importmap / Turbo の導入

## Architecture

### Existing Architecture Analysis
- JS 基盤なし（importmap / Turbo / Stimulus 未導入）、Tailwind は Play CDN。CSP 未設定。
- `DesignTokensHelper#icon`（aria-hidden 付与）と `ViewTokenUsage`（view 静的検査）が既存。
- 画面下部に固定ボトムナビ（z-50）と一覧画面の FAB（`bottom-24 right-4`, z-40）がある。

### Architecture Pattern & Boundary Map

```mermaid
flowchart TB
    C["Controller（後続チケット）<br/>redirect_to ..., notice: / flash.now[:alert] ="] --> F[(flash)]
    L["layouts/application.html.erb<br/>render 'shared/toasts'"] --> R["shared/_toasts.html.erb<br/>コンテナ + インラインスクリプト"]
    R -->|toast_messages(flash)| H["ToastHelper"]
    H --> F
    R -->|"1 件ごと"| T["shared/_toast.html.erb<br/>(type:, message:)"]
    V["任意の view"] -->|"render 'shared/toast', type:, message:"| T
    T --> I["DesignTokensHelper#icon"]
```

**境界**: 本チケットが所有するのは `app/helpers/toast_helper.rb`, `app/views/shared/_toasts.html.erb`, `app/views/shared/_toast.html.erb`, レイアウトの 1 行, テスト（`test/helpers/toast_helper_test.rb`, `test/views/toast_view_test.rb`, `test/views/shared_token_usage_test.rb`, `test/integration/toast_flow_test.rb`）。

### Technology Stack

| Layer | Choice | Role | Notes |
|---|---|---|---|
| View | ERB partial + Tailwind（CDN） | トースト描画 | トークン由来クラスのみ。`motion-safe:` / `motion-reduce:` バリアント |
| Helper | ActionView helper | flash の正規化・種類定義 | |
| Script | インライン JS（ES5 相当、依存なし） | 自動非表示・保留・閉じる | `javascript_tag nonce: true`（将来の CSP 有効化に備える） |
| Test | Minitest（ActionView::TestCase / IntegrationTest） | 描画・属性・フロー | JS 挙動はシステムテスト未導入のため手動確認 |

## System Flows

```mermaid
stateDiagram-v2
    [*] --> 表示中: ページ描画（flash あり）
    表示中 --> 保留中: mouseenter / focusin
    保留中 --> 表示中: mouseleave / focusout（タイマー再開）
    表示中 --> 非表示: 4 秒経過（notice のみ）
    表示中 --> 非表示: 閉じるボタン
    保留中 --> 非表示: 閉じるボタン
    非表示 --> [*]: DOM から削除（reduced-motion 時は即時、それ以外は 200ms フェード後）
```

## Requirements Traceability

| Req | 概要 | 手段 |
|---|---|---|
| 1.1, 1.2 | notice / alert の表示 | `ToastHelper#toast_messages` + `_toasts` |
| 1.3, 1.4 | 両方・配列 | `toast_messages` が種類順（notice → alert）・配列展開 |
| 1.5 | 空は非表示 | `compact_blank` |
| 1.6 | 他キー無視 | `TYPES` に定義された種類のみ |
| 1.7 | エスケープ | ERB 自動エスケープ（`html_safe` 不使用） |
| 2.1, 2.2 | 配色・アイコン・トークン | `_toast` の種類別クラス、`icon` ヘルパ |
| 2.3 | トークンスキャン | `test/views/shared_token_usage_test.rb` |
| 2.4, 2.5 | 位置・操作非妨害 | `fixed bottom-40 z-[60]`, コンテナ `pointer-events-none` / トースト `pointer-events-auto` |
| 3.1, 3.2 | ARIA | `TYPES[:notice][:role] = "status"` + `aria-live="polite"`、alert は `role="alert"` |
| 3.3 | 閉じるボタン | `<button type="button" aria-label="通知を閉じる">` |
| 3.4 | アイコン非表示 | `icon` ヘルパ（aria-hidden） |
| 3.5 | reduced-motion | `motion-safe:transition` + JS で `matchMedia` 判定し即時削除 |
| 4.1, 4.2 | 自動非表示（notice のみ） | `data-toast-timeout="4000"`（alert は属性なし） |
| 4.3, 4.4 | 閉じる・保留 | インラインスクリプト |
| 4.5, 4.6 | 依存なし・JS 無効時 | インライン JS、トーストは初期表示状態で描画 |
| 5.1 | flash API | Rails 標準 flash |
| 5.2 | 単体描画 | `render "shared/toast", type:, message:` |
| 5.3 | レイアウト | `render "shared/toasts"` 1 行 |
| 5.4 | テスト専用ルート | `with_routing` + テスト内コントローラ |
| 5.5 | 配線しない | 差分レビュー |

## Components and Interfaces

### ToastHelper（app/helpers/toast_helper.rb）

```ruby
module ToastHelper
  # 種類ごとの振る舞い（配色クラスは view 側に置き、トークンスキャン対象にする）
  TYPES = {
    notice: { role: "status", live: "polite", icon: "check_circle", timeout: 4000 },
    alert:  { role: "alert",  live: nil,      icon: "error",        timeout: nil  }
  }.freeze

  ToastMessage = Data.define(:type, :message)

  # flash を表示順（notice → alert）のトースト列に正規化する
  def toast_messages(source = flash) -> Array[ToastMessage]

  # 種類の振る舞い定義を返す
  def toast_config(type) -> Hash   # raise ArgumentError（未知の種類）
end
```
- `source` は flash（`ActionDispatch::Flash::FlashHash`）または Hash（キーは String/Symbol）。値は String または Array[String]。

### shared/_toasts.html.erb（コンテナ）
- `<div id="toast-region" data-testid="toast-region" class="pointer-events-none fixed inset-x-0 bottom-40 z-[60] flex flex-col items-center gap-2 px-4">` を常に描画（空でも DOM に存在）。
- `toast_messages` の各要素を `shared/toast` で描画。
- 末尾に `javascript_tag nonce: true` でインラインスクリプト（トーストが 0 件なら出力しない）。

### shared/_toast.html.erb（単体）
- locals: `type:`（`:notice` / `:alert`）, `message:`（String）
- 属性: `data-toast`, `data-toast-type`, `data-testid="toast"`, `role`, `aria-live`（notice のみ）, `aria-atomic="true"`, `data-toast-timeout`（notice のみ）
- 配色:
  - notice: `bg-inverse-surface text-inverse-on-surface`、アイコン `check_circle`（`text-inverse-primary`）
  - alert: `bg-error-container text-on-error-container`、アイコン `error`（`text-error`）
- 共通: `pointer-events-auto w-full max-w-md flex items-start gap-3 rounded-xl px-4 py-3 shadow-lg font-body text-sm motion-safe:transition motion-safe:duration-200`
- 閉じるボタン: `<button type="button" data-toast-close aria-label="通知を閉じる">` + `icon "close"`

### インラインスクリプト（契約）
- 対象: `#toast-region [data-toast]`
- `data-toast-timeout`（ms）があれば自動非表示。`mouseenter` / `focusin` で停止、`mouseleave` / `focusout`（領域外へ）で再開。
- `[data-toast-close]` クリックで非表示。
- 非表示: reduced-motion なら即 `remove()`、それ以外は `opacity-0 translate-y-2` を付与し 200ms 後に `remove()`。
- 多重実行防止: `data-toast-bound` を付与。

### 後続チケット向け利用方法
```ruby
# 成功（リダイレクト後に表示）
redirect_to item_path(item), notice: "牛乳を 1 本使いました"
# 失敗（同一リクエストで再描画）
flash.now[:alert] = "数量が在庫を超えています"
render :show, status: :unprocessable_entity
```
```erb
<%# 任意の位置に単体で描画（プレビュー・空状態の補助など） %>
<%= render "shared/toast", type: :notice, message: "保存しました" %>
```

## Error Handling
| ケース | 挙動 |
|---|---|
| 未知の種類で `render "shared/toast"` | `ArgumentError`（開発時に検知） |
| flash 値が nil / 空文字 / 空配列 | 表示しない |
| 非文字列値（数値など） | `to_s` して表示 |
| JS 無効 / スクリプトエラー | トーストは表示されたまま。閉じる・自動非表示のみ無効 |

## Testing Strategy
- **Helper**（`test/helpers/toast_helper_test.rb`）: 正規化（順序・配列・空・他キー・Hash 入力）、`toast_config`（未知の種類で例外）
- **View**（`test/views/toast_view_test.rb`）: notice / alert の role・aria・timeout 属性、アイコン aria-hidden、閉じるボタン、エスケープ、0 件時はスクリプトなし・コンテナあり、reduced-motion クラス、スクリプトの主要契約（`prefers-reduced-motion`, `data-toast-timeout`, `data-toast-close`）
- **Token scan**（`test/views/shared_token_usage_test.rb`）: `app/views/shared/**/*.erb`
- **Integration**（`test/integration/toast_flow_test.rb`）: `with_routing` でテスト専用ルート/コントローラを定義し、`redirect_to ..., notice:` → follow → トースト表示、`flash.now[:alert]` → 表示、次のリクエストで消えること。`GET /` にコンテナがあること。
- **Manual**: iPhone 幅で 4 秒後に notice が消える／ホバーで保留／alert は残る／閉じる／OS の視差効果を減らす設定でアニメーションなし（システムテスト未導入のため）

### TDD サイクル
1. Helper → 2. 単体 partial → 3. コンテナ + スクリプト → 4. トークンスキャン → 5. レイアウト + 統合 → 6. Refactor

## Security Considerations
- メッセージは ERB で自動エスケープ（`html_safe` / `raw` を使わない）。テストで `<script>` 文字列がエスケープされることを確認。
- インラインスクリプトは `javascript_tag nonce: true` で出力。現状 CSP は無効だが、有効化時は nonce generator 設定のみで動作する。
- flash にユーザー入力をそのまま入れる場合も、エスケープにより XSS にならない。

## Performance & Scalability
- スクリプトは 1KB 未満、トーストがあるページでのみ出力。DOM 走査はトースト件数分のみ。

## Migration Strategy
- 既存画面への影響はレイアウト末尾のコンテナ追加のみ。flash を設定しない限り見た目は変わらない。
