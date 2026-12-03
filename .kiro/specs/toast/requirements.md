# Requirements Document

## Project Description (Input)
TICKET-020 トースト表示（GitHub Issue #28）。操作後のフィードバックとして Rails の flash（notice / alert）からトーストを表示する再利用可能なコンポーネントをレイアウトに配置する。notice は role="status" aria-live="polite"、alert は role="alert"。JS 基盤（importmap/Stimulus）が無いため CDN 構成と整合するインラインの小さなスクリプトで自動非表示し、prefers-reduced-motion を尊重する。DesignTokens クラスと icon ヘルパを使い、トークンスキャンの対象に追加する。後続（TICKET-010 / 017）が呼べるヘルパ / partial API とテスト用の発火手段を用意するが、実アクションへの配線はしない。レイアウト変更はトーストコンテナの描画のみ。feature name: toast

## Introduction

本仕様は、在庫番の操作（使う・補充・買い物リスト追加など）の成功・失敗を利用者に伝える「トースト」表示の要件を定める。product.md の Design Principles「空状態 UI・リトライ導線・トーストで操作フィードバックを明示」に対応する共通 UI 部品であり、本チケットでは部品と表示経路（Rails の flash）までを提供し、実際の操作への配線は TICKET-010（アクション）/ TICKET-017（買い物連携）で行う。

## Requirements

### Requirement 1: flash からのトースト表示
**Objective:** 在庫番の利用者として、操作の結果をすぐに知りたい、なぜなら操作が成功したか失敗したかを迷わず判断するためである

#### Acceptance Criteria
1. When 成功メッセージ（flash `notice`）が設定された状態で画面が表示される, the Toast component shall そのメッセージを成功トーストとして表示する。
2. When エラーメッセージ（flash `alert`）が設定された状態で画面が表示される, the Toast component shall そのメッセージをエラートーストとして表示する。
3. When notice と alert の両方が設定されている, the Toast component shall 両方のトーストを表示する。
4. When 1 つの種類に複数のメッセージ（配列）が設定されている, the Toast component shall メッセージごとにトーストを表示する。
5. If flash が空、またはメッセージが空文字である, then the Toast component shall トーストを表示しない。
6. If notice / alert 以外の flash キーが設定されている, then the Toast component shall それをトーストとして表示しない。
7. The Toast component shall メッセージを HTML エスケープして表示する。

### Requirement 2: 見た目とデザイントークン
**Objective:** 利用者として、成功とエラーを見た目で区別したい、なぜなら一目で結果を判断するためである

#### Acceptance Criteria
1. The Toast component shall 成功とエラーで異なる配色とアイコンを用いる。
2. The Toast component shall 配色・角丸・フォントにデザイントークン由来のクラスのみを用い、アイコンは共通の icon ヘルパで描画する。
3. The view token usage test shall トーストの view をスキャン対象に含め、禁止パターンが無いことを検証する。
4. The Toast component shall 画面下部（ボトムナビゲーションと重ならない位置）に、モバイル幅に収まる幅で表示する。
5. While トーストが表示されていない, the Toast container shall 下にある画面要素の操作を妨げない。

### Requirement 3: アクセシビリティ
**Objective:** スクリーンリーダー利用者として、トーストの内容を読み上げで知りたい、なぜなら視覚に頼らず操作結果を把握するためである

#### Acceptance Criteria
1. The Toast component shall 成功トーストを `role="status"`・`aria-live="polite"` で提供する。
2. The Toast component shall エラートーストを `role="alert"` で提供する。
3. The Toast component shall トーストごとに「閉じる」ボタンを持ち、ボタンはアクセシブルな名前と `type="button"` を持つ。
4. The Toast component shall アイコンを支援技術から隠す。
5. Where 利用者が視差効果を減らす設定（prefers-reduced-motion: reduce）をしている, the Toast component shall 表示・非表示のアニメーションを行わない。

### Requirement 4: 自動非表示と手動クローズ
**Objective:** 利用者として、トーストが邪魔にならないようにしたい、なぜなら次の操作をすぐ行うためである

#### Acceptance Criteria
1. When 成功トーストが表示されてから一定時間（4 秒）経過する, the Toast component shall 成功トーストを自動的に非表示にする。
2. The Toast component shall エラートーストを自動的には非表示にしない（利用者が読み終えるまで残す）。
3. When 「閉じる」ボタンが押される, the Toast component shall そのトーストを非表示にする。
4. While ポインタがトーストに重なっている、またはトースト内にフォーカスがある, the Toast component shall 自動非表示を保留する。
5. The Toast component shall 追加の JavaScript 依存（gem・npm パッケージ・importmap）を導入せずに動作する。
6. If JavaScript が無効である, then the Toast component shall トーストの内容を表示したまま画面の利用を妨げない。

### Requirement 5: 後続チケット向け API と検証手段
**Objective:** 開発者として、操作の結果をトーストで簡単に伝えたい、なぜなら TICKET-010 / 017 でフィードバックを統一的に実装するためである

#### Acceptance Criteria
1. The Toast component shall コントローラで Rails 標準の flash（`redirect_to ..., notice:` / `flash.now[:alert] = ...`）を設定するだけで表示される。
2. The Toast component shall 任意の view から種類とメッセージを指定して単体のトーストを描画できる部品を提供する。
3. The application layout shall トーストのコンテナを全画面共通で描画し、それ以外のレイアウト変更を行わない。
4. The test suite shall flash を設定してリダイレクトした画面でトーストが表示されることを、テスト専用のルートで検証する（本番のルート・コントローラは追加しない）。
5. The Toast component shall 実際の操作（使う・補充・買い物）への配線を本チケットでは行わない。
