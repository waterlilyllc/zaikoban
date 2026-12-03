# Research & Gap Analysis — toast

## Summary
- **Feature**: `toast`
- **Discovery Scope**: Extension（既存レイアウト・デザイントークン基盤に共通 UI 部品を追加）
- **Key Findings**:
  - JS 基盤は無い（Gemfile に importmap-rails / turbo-rails / stimulus-rails なし、`app/javascript` なし）。Tailwind も CDN の `<script>`。→ 自動非表示はインライン `<script>` で実装するのが現構成と整合する。
  - CSP は未設定（`content_security_policy.rb` はすべてコメントアウト）。インラインスクリプトは現状ブロックされない。将来 CSP を有効化する場合は nonce 対応が必要（`javascript_tag nonce: true` を使えば移行容易）。
  - `flash` の利用箇所はアプリ内に無い（新規導入）。
  - デザイントークン: `inverse-surface` / `inverse-on-surface` / `inverse-primary`（MD3 のスナックバー配色）、`error-container` / `on-error-container` が定義済み。
  - `DesignTokensHelper#icon` が `aria-hidden="true"` 付きでアイコンを描画する。`test/support/view_token_usage.rb` の `define_token_usage_tests` で view ディレクトリ単位の禁止パターン検査ができる（home / stocks が利用中）。
  - 画面下部には固定ボトムナビ（`z-50`, 高さ約 72〜80px）と、一覧画面の FAB（`fixed bottom-24 right-4 z-40`, 56px）がある。トーストはこれらと重ならない高さに置く必要がある。
  - レイアウト `application.html.erb` は `<body>` 内で `yield` のみ。並行チケット（TICKET-004 / 006）は home / stocks の view を変更中で、レイアウトは触らない前提。

---

## Requirement-to-Asset Map

| Req | 要件概要 | 既存資産 | ギャップ | 分類 |
|---|---|---|---|---|
| Req 1 | flash → トースト | Rails flash | flash を種類別メッセージ列に正規化するヘルパ、描画 partial | Missing |
| Req 2 | トークン・位置 | DesignTokens / icon ヘルパ / ViewTokenUsage | トースト partial と shared の token スキャンテスト | Missing |
| Req 3 | アクセシビリティ | icon ヘルパの aria-hidden | role / aria-live / 閉じるボタン / motion-reduce | Missing |
| Req 4 | 自動非表示・手動クローズ | なし（JS 基盤なし） | インラインスクリプト | Missing |
| Req 5 | API・テスト用発火 | layout | レイアウトにコンテナ追加、`with_routing` によるテスト専用ルート | Missing |

---

## Implementation Approach Options

### Option A: Stimulus / importmap を導入
- ✅ Rails 7 標準の JS 構成
- ❌ gem 追加・`app/javascript` 新設・レイアウトへの importmap タグ追加が必要で、並行チケットとの衝突面が大きい。トースト 1 つのためには過剰

### Option B: CSS のみ（`@keyframes` で一定時間後に非表示）
- ✅ JS 不要
- ❌ ホバー / フォーカス中の保留や閉じるボタンの実装が困難。非表示後も DOM に残り、支援技術から見え続ける

### Option C: partial + 小さなインラインスクリプト（推奨）
- ✅ 依存追加なし、Tailwind CDN 構成と一貫。タイマー・保留・閉じる・reduced-motion 判定を数十行で実装可能
- ✅ JS 無効時もトーストは表示されたまま（Progressive enhancement）
- ❌ CSP 有効化時に nonce 対応が必要（`javascript_tag nonce: true` で吸収）

**推奨**: Option C。

## Placement Options（Req 2.4）
| 案 | 評価 |
|---|---|
| 上部固定 | ボトムナビ / FAB と干渉しないが、MD3 のスナックバー慣習と異なり、ヘッダーを覆う |
| 下部・ボトムナビ直上（bottom-24） | 一覧画面の FAB（bottom-24〜bottom-38 相当）と横方向に重なる |
| 下部・FAB の上（bottom-40） | ナビ・FAB と重ならず、親指の届く範囲。**推奨** |

## Risks & Mitigations
| リスク | 対策 |
|---|---|
| ページ読み込み時点で存在する live region は読み上げられない SR がある | コンテナ（空）を常時描画し、トーストは `role` を個別に付与。JS で描画直後に再挿入するのは過剰なため MVP では行わない（申し送り） |
| 並行チケットのレイアウト変更と衝突 | レイアウトへの追加は `render "shared/toasts"` 1 行のみ |
| エラーの自動消去でメッセージを読み逃す（WCAG 2.2.1） | alert は自動非表示しない |

## Research Needed
- なし。

---

## Design Review（validate-design 結果）

**判定: GO**

### Critical Issues（最大 3 件）
1. **JS 挙動の自動テストが無い**（影響: 中）
   - システムテスト未導入（`config.generators.system_tests = nil`）のため、自動非表示・保留・閉じるは自動検証できない。
   - 対応: スクリプトの契約（参照する data 属性・`prefers-reduced-motion` 判定）を view テストで固定し、挙動は手動確認手順を PR に記載。システムテスト導入時に追加する。
2. **ページ読み込み時の live region 読み上げ**（影響: 中）
   - 初期 HTML に含まれる `role="status"` は SR によっては読み上げられない。`role="alert"` は概ね読み上げられる。
   - 対応: MVP では許容。Turbo / fetch 導入時（クライアント側でトーストを挿入する時点）で常設コンテナへの挿入方式に切り替えると自然に解消する（コンテナは既に常設）。
3. **Tailwind Play CDN と動的クラス**（影響: 低）
   - 非表示時に JS で付与する `opacity-0` / `translate-y-2` は初期 HTML に無いクラス。
   - 対応: Play CDN は DOM の class 変更を監視して CSS を生成するため動作する。将来ビルド方式へ移行する際は safelist に追加する旨を partial にコメントする。

### Strengths
- 表示経路を Rails 標準の flash に限定したことで、後続チケットは追加 API を覚えずに利用できる。
- 配色クラスを view 側に置き、既存のトークンスキャンでデザイントークン遵守を機械的に担保できる。

---

## Implementation Validation（validate-impl 結果）

**判定: GO**

| 観点 | 結果 |
|---|---|
| タスク完了 | tasks.md すべて `[x]` |
| 要件トレーサビリティ | Req 1〜5 を helper（9）/ view（11）/ トークンスキャン（7）/ 統合（3）テストで検証。4.1〜4.4・3.5 の JS 挙動は下記の手動確認 |
| テスト | `bin/rails test`: 全件 Green（回帰なし。件数は PR 参照） |
| JS 挙動（手動・ヘッドレス Chromium） | 初期表示 / ホバー中保留 / ホバー解除後 4 秒で notice 消去 / alert は残る / 閉じるで消去 / reduced-motion で即時消去 / フォーカス中保留 — すべて PASS（確認用スクリプトはリポジトリに含めない） |
| スコープ | レイアウト変更は `render "shared/toasts"` 1 行のみ。gem・JS 依存追加なし。home / stocks の view・controller・routes は未変更 |

### 設計からの差分（Warning）
- 統合テストのテスト専用ルートは `with_routing` ではなく、`Rails.application.routes` に一時追加して終了時に `reload_routes!` で戻す方式にした（Rails 7.1 の IntegrationTest では `with_routing` がアプリのルートに反映されず 404 になるため）。
- コンテナの位置は `bottom-40`（ボトムナビと一覧画面の FAB の上）。画面によっては下寄りの余白が大きく見える可能性があり、TICKET-023（スマホ最適化）で再調整余地あり。
