# Technology Stack

## Architecture

Docker ベースのコンテナ化されたモノリシック Rails アプリケーション。サーバーサイドレンダリング（ERB）+ Tailwind CSS による UI 構築を基本とする。

## Core Technologies

- **Language**: Ruby 3.2.8
- **Framework**: Ruby on Rails 7.1
- **Database**: PostgreSQL 15
- **Cache/Queue**: Redis 7
- **Web Server**: Puma
- **CSS**: Tailwind CSS（MVP 期は CDN 経由、`plugins=forms,container-queries`）
- **Fonts/Icons**: Noto Sans JP（本文）、Material Symbols Outlined（アイコン）

## Key Libraries

- **sprockets-rails**: アセットパイプライン
- **jbuilder**: JSON API レスポンス構築
- **bootsnap**: 起動時間の最適化
- **pg**: PostgreSQL アダプター

## Development Standards

### Code Quality

- Rails 標準の規約に従う（Convention over Configuration）
- MVC パターンの厳守

### UI / Design Tokens

- カラー・角丸・フォントはデザイントークンとして共通化し、ERB 側でのクラス直書きを減らす
- トークンの単一定義元は `lib/design_tokens.rb`（`DesignTokens`、FIX HTML 準拠の M3 カラーロール 47 色・角丸・フォント）。`tailwind.config.theme.extend` は `layouts/_tailwind.html.erb` で `tailwind_theme_extend_json` から生成し、値をレイアウトに直書きしない
- ビューでは `bg-surface` / `text-on-surface-variant` / `border-outline-variant` / `rounded-xl` / `font-headline` などトークン由来クラスを使い、`slate-*` 等の既定パレット・`white`/`black`・任意値色（`text-[#...]`）は使わない
- フォント: 本文 `font-sans`（= `font-body`、Noto Sans JP 優先）、見出し `font-headline`、ラベル `font-label`。`font-display` は TICKET-001 互換エイリアスで新規利用しない
- アイコンは `icon "name", filled: false, class: "..."`（`DesignTokensHelper#icon`）で描画する（`aria-hidden="true"` 付与、塗りつぶしは `icon-filled`）。`material-symbols-outlined` の直書きや `font-variation-settings` のインライン指定はしない
- 画面遷移は `link_to` による実リンク（`<a href>`）で行い、ボタンや JavaScript で遷移させない。リンクには `focus_ring_class`（`DesignTokensHelper`、キーボード操作時だけ `outline-primary` の枠を表示）を付ける。アイコンだけのリンクには `aria-label` を付ける
- 未実装の画面へ導線を先に張るときは、最小のプレースホルダ（例: `stocks/_placeholder.html.erb`）を置いて 404 にしない。一覧への検索・絞り込みの意図はクエリパラメータ（`focus=search`、`filter=expiring|restock|unstored`）で渡す（契約は `.kiro/specs/home-navigation/design.md`）
- 詳細画面は品目（Item）単位で `/items/:id`（`ItemsController#show`、存在しない id は 404）。詳細へのリンクは、遷移先の品目が DB に実在するときだけ張る。デモや未保存のデータは一覧（`/stocks`）や `#` に遷移させる（`ItemsHelper#item_or_stocks_path`、`StockCardPresenter#url`）
- 動作が未実装のボタンは `type="button"` と `aria-disabled="true"` にし（`disabled` にはしない）、準備中であることをテキストで示す。後続チケットが動作を結び付けるためのフックは `data-` 属性で持たせる（例: 詳細画面の `data-item-action` / `data-item-id`。契約は `.kiro/specs/item-detail/design.md`）
- 状態を変える操作は、JS なしの `button_to`（POST・CSRF トークン付き）で行う。ルートは操作を名詞にした単数リソース（例: `resource :consumption` / `:replenishment` / `:purchase`）にし、操作元（同一ホストの Referer）へ `redirect_back_or_to ..., status: :see_other` で戻って、結果をトーストで伝える。数量の増減は行ロック（`with_lock`）の中で再読み込みして計算する（例: `StockAdjustment`）
- POST / DELETE のあとのリダイレクトは常に 303（`status: :see_other`）。操作ごとの遷移先・通知・次の操作は `.kiro/specs/completion-flow/design.md` の遷移規則に従う
- 画面左上の戻るリンクは `back_link(default:, from:)`（`BackLinkHelper` → `BackLink.resolve`）で作る。戻り先は return_to / 同一ホストの Referer を、GET のルートと画面ごとに許可した `controller#action` で検証し、ラベルは行き先（「ホームへ戻る」など）にする
- DB を読む画面は `includes` で関連を事前読み込みし、在庫の件数に依存しないクエリ数をテストで保証する（`sql.active_record` を購読して数える）
- モバイル優先で設計し、PC はブレークポイントで調整

### Testing

- システムテストは生成しない設定（`config.generators.system_tests = nil`）
- debug gem を開発・テスト環境で使用

## Development Environment

### Required Tools

- Docker & Docker Compose
- Ruby 3.2.8（.ruby-version で管理）

### Dockerfile 構成

- **Dockerfile**: 本番用マルチステージビルド（`BUNDLE_WITHOUT=development`、非 root 実行）
- **Dockerfile.dev**: 開発用（WORKDIR=`/app`、バインドマウント前提、bundler/PG client 同梱）

### Common Commands

```bash
# 開発環境起動（web: localhost:3006 → 3000, db: 5436, redis: 6382）
docker-compose up

# コンテナ内で Rails コマンド実行
docker-compose exec web bin/rails <command>

# データベースセットアップ
docker-compose exec web bin/rails db:setup
```

## Key Technical Decisions

- **Docker 優先**: 開発環境は Docker Compose で統一（web / db / redis）
- **PostgreSQL 採用**: データ整合性と拡張性を重視
- **Redis 準備**: Action Cable・キャッシュ・将来のジョブ用に常時起動
- **Tailwind CDN（MVP）**: 初期スピード優先。ビルドパイプライン化は将来検討

---
_Document standards and patterns, not every dependency_
_updated_at: 2026-04-18_
