# Requirements Document

## Project Description (Input)
TICKET-007 検索UI（GitHub Issue #14）。備蓄一覧（`/stocks`）で品名による検索を提供する。作業内容は「検索入力欄」「入力状態 UI」「0 件時の空状態表示」、完了条件は「入力に応じてリストが絞り込まれる」。

PM 決定により、あわせて以下を行う。
- `/stocks` を DummyStocks から実データ（`Stock.includes(:item, :location, box: :location).by_expiry`）に切り替え、DummyStocks を削除する。
- `params[:focus] == "search"` のとき検索欄を autofocus する（TICKET-004 の導線）。
- PR #39 のレビュー指摘として「場所未設定」の文言を共通の `LocationLabel` に移す。

feature name: stock-search

## Introduction

本仕様は、備蓄一覧の品名検索（サーバーサイドの GET 検索）と、検索状態の UI（入力値の保持・件数表示・クリア・0 件の空状態）を定義する。

検索は JavaScript に依存しないプログレッシブエンハンスメントとして実装する。新しい JS 依存は追加しない。

カテゴリ絞り込み（`filter`、TICKET-019）、空状態の磨き込み（TICKET-018）、layout・home の view・routes の変更は対象外とする。

## Requirements

### Requirement 1: 実データによる一覧表示
**Objective:** 利用者として、登録済みの備蓄を一覧で見たい、なぜなら実際の在庫を把握するためである

#### Acceptance Criteria
1. When 利用者が `/stocks` を開く, the Stocks controller shall DB に登録された Stock を期限の近い順（期限なしは末尾）にカードで表示する。
2. The Stocks controller shall Stock とその item / location / box（箱の場所を含む）を一括で読み込み、件数に比例したクエリ（N+1）を発生させない。
3. The Rails application shall DummyStocks（ダミーデータ）を削除する。
4. While Stock が 1 件も登録されていない, the Stock list view shall 「まだ備蓄が登録されていません」の空状態を表示する。

### Requirement 2: 品名検索
**Objective:** 利用者として、品名の一部で備蓄を絞り込みたい、なぜなら目的の品を素早く見つけるためである

#### Acceptance Criteria
1. When `GET /stocks?q=<語>` を受け取る, the Stock search shall Item の名前に検索語を含む Stock だけを返す（部分一致）。
2. The Stock search shall 英字の大文字と小文字を区別しない。
3. The Stock search shall 検索語の前後の空白（全角スペースを含む）を除去してから検索する。
4. If 検索語が空・空白のみ・未指定である, then the Stock search shall 絞り込みを行わず全件を返す。
5. The Stock search shall 検索語に含まれる `%` `_` `\` をワイルドカードではなく文字として扱う。
6. If `q` が文字列以外（配列・ハッシュ）で渡される, then the Stocks controller shall エラーにせず、未指定として扱う。
7. The Stock search shall 絞り込み後も期限の近い順を維持する。
8. If 検索語が上限の長さ（100 文字）を超える, then the Stock search shall 上限までに切り詰めて検索する。
9. If 未対応のパラメータ（例: `filter`）が付いている, then the Stocks controller shall それを無視して通常どおり応答する。

### Requirement 3: 検索フォーム
**Objective:** 利用者として、検索欄から Enter で検索したい、なぜなら片手で素早く操作するためである

#### Acceptance Criteria
1. The Stock list view shall 既存の検索バーを `GET /stocks` に送信するフォームで囲み、検索ランドマーク（`role="search"`）とする。
2. The Stock list view shall 検索入力欄に `<label>` で関連付けたアクセシブルネーム「備蓄を検索」を付与する。
3. When 検索結果を表示する, the Stock list view shall 入力欄に現在の検索語（正規化後）を保持して表示する。
4. When 利用者が入力欄で Enter を押す, the Stock list view shall JavaScript なしでフォームを送信する。
5. Where 検索語が指定されている, the Stock list view shall 検索条件をクリアして全件表示に戻るクリア操作（アクセシブルネーム付き）を表示する。
6. If 検索語が指定されていない, then the Stock list view shall クリア操作を表示しない。
7. When `focus=search` パラメータが指定される, the Stock list view shall 検索入力欄に autofocus を付ける。
8. The Stock list view shall FIX HTML の見た目とデザイントークン規約を維持する。

### Requirement 4: 入力状態 UI
**Objective:** 利用者として、何で検索して何件見つかったかを知りたい、なぜなら結果を正しく解釈するためである

#### Acceptance Criteria
1. Where 検索語が指定されている, the Stock list view shall 「「<語>」の検索結果 N件」を表示する。
2. The Stock list view shall 件数表示を支援技術に通知される領域（`role="status"`）に置く。
3. If 検索語が指定されていない, then the Stock list view shall 件数表示を行わない。
4. The Stock list view shall 検索語を ERB の既定エスケープで出力する。

### Requirement 5: 0 件時の空状態
**Objective:** 利用者として、検索で何も見つからないことを明確に知りたい、なぜなら「備蓄が無い」と「検索で見つからない」を区別するためである

#### Acceptance Criteria
1. When 検索結果が 0 件である, the Stock list view shall 「備蓄が無い」空状態とは別の「一致する備蓄はありません」空状態を表示する。
2. The no-results empty state shall 検索語を含む説明と、検索をクリアする導線を含む。
3. The no-results empty state shall 装飾アイコンを支援技術から隠し、テキストで意味を伝える。
4. The Stock list view shall 空状態の文言・イラストの磨き込みを本チケットで行わない（TICKET-018）。

### Requirement 6: 共通の場所ラベル
**Objective:** 開発者として、「場所未設定」の文言を 1 か所で管理したい、なぜなら画面間で文言をずらさないためである

#### Acceptance Criteria
1. The Rails application shall 「場所未設定」を共通モジュール `LocationLabel` に定義する。
2. The StockCardPresenter shall `LocationLabel` の文言を使う。
3. The HomeDashboard shall 既存の公開定数 `UNSET_LOCATION_LABEL` を維持しつつ、値を `LocationLabel` から参照する。

### Requirement 7: 非機能・スコープ
**Objective:** 開発者として、安全性と並行作業の境界を守りたい

#### Acceptance Criteria
1. The Stock search shall 検索語を SQL にプレースホルダで渡し、文字列連結で SQL を組み立てない。
2. The Rails application shall 本チケットで layout・home の view・`config/routes.rb` を変更しない。
3. The Rails application shall 検索ロジックをクエリオブジェクトとして切り出し、単体テストで検証する。
4. The Stock list view shall 共有のトークン静的検査に違反しない。
