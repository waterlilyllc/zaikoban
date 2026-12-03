# Requirements Document

## Project Description (Input)
TICKET-002 デザイントークンをTailwindに反映する（GitHub Issue #6）。色・角丸・フォント（Noto Sans JP優先）・Material Symbols 設定を共通化し、ホーム画面にトークンを適用してクラス直書き（任意 hex 値等）を減らす。基準は docs/ui/stock-list-fixed.html の tailwind config。Tailwind CDN 維持・gem 追加なし。TICKET-003/004/005/021 はスコープ外。feature name: design-tokens

## Introduction

本仕様は、在庫番（Zaikoban）アプリの UI で使用するデザイントークン（カラー・角丸・フォント・アイコン設定）を一箇所に集約し、Tailwind CSS（CDN）の設定へ反映するための要件を定義する。

TICKET-001（home-layout）では `application.html.erb` のインライン `tailwind.config` に `primary` / `secondary` の 2 色と `fontFamily.sans` / `fontFamily.display` のみを暫定定義した。一方、デザイン基準である FIX HTML（`docs/ui/stock-list-fixed.html`）は Material Design 3 系の 47 色のカラーロール、角丸スケール、`headline` / `body` / `label` のフォントファミリを定義している。ホーム画面は現在 `slate-*` / `white` などの Tailwind 既定パレットを直接記述しており、FIX HTML のトーンと一致していない。

本チケットでは、トークンの単一の定義元（Single Source of Truth）を設け、レイアウトはそこから Tailwind 設定を生成し、ホーム画面はトークン由来のクラスのみで配色・角丸・フォントを表現する状態にする。後続の画面（TICKET-005 備蓄一覧など）は同じトークンを利用できる。

## Requirements

### Requirement 1: デザイントークンの単一定義元
**Objective:** 開発者として、色・角丸・フォントのトークンを一箇所で管理したい、なぜなら画面ごとの値のぶれを防ぎ変更を一括で反映するためである

#### Acceptance Criteria
1. The Design Token module shall カラー・角丸・フォントファミリのトークンを単一の Ruby 定義元に保持する。
2. The Design Token module shall トークン値を不変（frozen）なデータとして公開し、実行時の書き換えを防ぐ。
3. The application layout shall Tailwind 設定（`theme.extend`）を Design Token module の値から生成し、レイアウト内に色・角丸・フォントの値を直書きしない。
4. When Design Token module のトークン値が変更される, the application layout shall 追加のビュー変更なしに変更後の値を Tailwind 設定へ反映する。
5. The Design Token module shall 新たな gem や JavaScript ビルドパイプラインを必要としない。

### Requirement 2: カラートークン
**Objective:** 利用者として、FIX HTML と同じ配色のホーム画面を見たい、なぜならアプリ全体の視覚的一貫性を保つためである

#### Acceptance Criteria
1. The Design Token module shall FIX HTML の `tailwind.config` に定義された全カラーロール（`primary`, `on-primary`, `primary-container`, `secondary`, `surface`, `on-surface`, `on-surface-variant`, `outline`, `outline-variant`, `error` など 47 色）を同一の名前と値で定義する。
2. The Design Token module shall `primary` を `#335278`、`secondary` を `#48654c` として定義する（TICKET-001 の値を維持する）。
3. The Design Token module shall すべてのカラー値を `#rrggbb` 形式（小文字 6 桁 16 進）で定義する。
4. The application layout shall 定義済みの全カラーロールを Tailwind の `theme.extend.colors` に登録し、`bg-surface` / `text-on-surface-variant` などのユーティリティとして利用可能にする。

### Requirement 3: 角丸トークン
**Objective:** 開発者として、角丸の段階を共通化したい、なぜならカード・ボタン・チップの角丸を一貫させるためである

#### Acceptance Criteria
1. The Design Token module shall 角丸トークンとして `DEFAULT`=`0.25rem`、`lg`=`0.5rem`、`xl`=`0.75rem`、`full`=`9999px` を定義する（FIX HTML 準拠）。
2. The application layout shall 角丸トークンを Tailwind の `theme.extend.borderRadius` に登録する。
3. The Home view shall カード・ボタンの角丸に角丸トークン由来のクラス（`rounded` / `rounded-lg` / `rounded-xl` / `rounded-full` のいずれか）を使用し、任意値（例: `rounded-[12px]`）を使用しない。

### Requirement 4: フォントトークン（Noto Sans JP 優先）
**Objective:** 利用者として、日本語本文が Noto Sans JP で表示されてほしい、なぜなら可読性とデザインの統一性を保つためである

#### Acceptance Criteria
1. The Design Token module shall 本文用フォントファミリ（`sans` および `body`）の先頭を `Noto Sans JP` とし、末尾に汎用フォールバック `sans-serif` を含める。
2. The Design Token module shall 見出し用（`headline`）およびラベル用（`label`）フォントファミリを `Plus Jakarta Sans` → `Noto Sans JP` → `sans-serif` の順で定義する（FIX HTML 準拠、和文は Noto Sans JP で描画される）。
3. Where TICKET-001 で導入済みの `font-display` クラスが利用される, the Design Token module shall `display` ファミリを `headline` と同一の値で定義し、既存クラスの互換性を維持する。
4. The application layout shall Google Fonts から Noto Sans JP（400/500/700）と Plus Jakarta Sans を読み込む。
5. The application layout shall `<body>` に本文フォントトークン由来のクラスを適用する。
6. The Home view shall 見出しに `font-headline` を使用する。

### Requirement 5: Material Symbols 設定
**Objective:** 利用者として、アイコンが一貫した太さ・塗りで表示されてほしい、なぜなら視認性と状態の識別を容易にするためである

#### Acceptance Criteria
1. The application layout shall Google Fonts から Material Symbols Outlined（可変軸 wght / FILL）を読み込む。
2. The application layout shall `.material-symbols-outlined` に既定の `font-variation-settings`（FILL 0, wght 400）を共通スタイルとして定義する。
3. The application layout shall 塗りつぶしアイコン用の修飾クラス（FILL 1）を共通スタイルとして定義する。
4. The Icon helper shall アイコン名を受け取り、`material-symbols-outlined` クラスを持つ要素を生成する。
5. Where 塗りつぶし指定がある, the Icon helper shall 塗りつぶし用修飾クラスを付与する。
6. Where 追加クラスが指定される, the Icon helper shall それを生成要素の class 属性に追加する。
7. The Icon helper shall 生成要素に `aria-hidden="true"` を付与し、スクリーンリーダーがリガチャ文字列（例: `notifications`）を読み上げないようにする。
8. If アイコン名に HTML 特殊文字が含まれる, then the Icon helper shall それをエスケープして出力する。
9. The Home view shall すべてのアイコンを Icon helper 経由で描画する。

### Requirement 6: ホーム画面へのトークン適用と直書き削減
**Objective:** 開発者として、ホーム画面がトークンのみで配色されている状態にしたい、なぜなら今後のデザイン変更をトークン変更だけで反映するためである

#### Acceptance Criteria
1. The Home view shall テキスト色・背景色・枠線色にカラートークン由来のクラス（例: `text-on-surface`, `bg-surface-container-lowest`, `border-outline-variant`）を使用する。
2. The Home view shall Tailwind 既定のグレー系パレット（`slate-*` / `gray-*` / `zinc-*` / `neutral-*` / `stone-*`）および `white` / `black` の色クラスを使用しない。
3. The Home view shall 任意値記法による色指定（例: `text-[#335278]`, `bg-[#FCF9F3]`）を使用しない。
4. The application layout shall `<body>` の背景色・文字色をカラートークン（`bg-surface` / `text-on-surface`）で指定する。
5. The Home view shall TICKET-001 で定義した `data-testid`（`home-root` / `home-header` / `home-summary` / `home-actions` / `home-bottom-nav`）と partial 構成を維持する。

### Requirement 7: 既存挙動の維持と耐障害性
**Objective:** 開発者として、トークン化によって既存のホーム画面が壊れないことを保証したい、なぜなら回帰を防ぐためである

#### Acceptance Criteria
1. The application layout shall Tailwind CDN（`plugins=forms,container-queries`）、`darkMode: "class"`、`<script id="tailwind-config">` の構成を維持する。
2. The application layout shall `<html lang="ja" class="light">`、タイトル、viewport / charset、`csrf_meta_tags` / `csp_meta_tag` を維持する。
3. When 利用者が `/` に GET リクエストを送る, the Rails application shall HTTP 200 で応答する。
4. If Tailwind CDN または Google Fonts が取得できない, then the Home view shall 200 応答を維持し、テキストを読める状態を保つ。
5. The application layout shall 生成した Tailwind 設定を JavaScript 文字列として安全にエスケープして埋め込み、`</script>` 等によるスクリプト脱出を起こさない。

### Requirement 8: スコープ境界（除外事項）
**Objective:** プロジェクト管理者として、本チケットのスコープを明示したい、なぜなら並行チケットとの衝突を防ぐためである

#### Acceptance Criteria
1. The Home view shall 仮データ表示を含まない（TICKET-003 のスコープ）。
2. The Home view shall 画面遷移・リンク接続などの導線処理を含まない（TICKET-004 のスコープ）。
3. The Rails application shall 備蓄一覧画面・stocks コントローラ・ルーティングの変更を含まない（TICKET-005 のスコープ）。
4. The Rails application shall モデル・マイグレーション（`app/models`, `db/`）の変更を含まない（TICKET-021 のスコープ）。
5. The Rails application shall Tailwind のビルド統合（`tailwindcss-rails` 等の gem 追加）を含まない。
6. The Home view shall ダークモード配色の定義を含まない（`darkMode: "class"` の設定維持のみ）。

### Requirement 9: テスト可能性（TDD 前提）
**Objective:** 開発者として、トークン定義と適用状況を自動テストで検証したい、なぜなら直書きの再混入を防ぐためである

#### Acceptance Criteria
1. The Rails application shall Design Token module の値（カラー数・主要カラー値・角丸・フォント順序・不変性）を単体テストで検証できる。
2. The Rails application shall Icon helper の出力（クラス・塗りつぶし・aria-hidden・エスケープ）を helper テストで検証できる。
3. When request テストが `GET /` を実行する, the application layout shall トークン由来の Tailwind 設定値（例: `on-surface-variant` とその値）をレスポンスに含める。
4. The Rails application shall ホーム画面の view ファイル群にグレー系既定パレット・任意値色指定・Icon helper を経由しないアイコン要素が含まれないことをテストで検証できる。
5. The Rails application shall 追加テストを `test/` 配下の Rails 既定構成（`test/lib`, `test/helpers`, `test/controllers`, `test/views`）に配置する。
