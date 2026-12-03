# Requirements Document

## Project Description (Input)
TICKET-006 一覧カードUI（GitHub Issue #12）。備蓄一覧（`/stocks`）のカードに名前・場所・数量・期限を表示し、タップ可能な UI とする。完了条件は「ダミーデータでカードが複数表示される」。master に Item / Stock / Location / Box モデルが入ったため、Stock（と item / location / box）をカードのインターフェースへ変換するプレゼンタ（`StockCardPresenter`）を導入する。DB への問い合わせ・seed（TICKET-022 で並行作業中）には依存せず、未保存のモデルインスタンスでダミーデータを組み立てる。詳細画面 URL は TICKET-008 まで `#`。feature name: stock-card-ui

## Introduction

本仕様は、TICKET-005 で作成した備蓄カード partial（`stocks/_stock_card`）に、実モデル（`Stock` / `Item` / `Location` / `Box`）由来の表示内容を流し込むための要件を定義する。表示ロジック（場所の組み立て・数量の書式・期限の言い回し）は view から切り離してプレゼンタに集約し、単体テストで境界値を保証する。

画面の見た目は引き続き `docs/ui/stock-list-fixed.html` とデザイントークン規約（TICKET-002）に従う。データ取得（DB クエリ）・seed・詳細画面・「使った」の非同期処理は本チケットの対象外とする。

## Requirements

### Requirement 1: カードプレゼンタ
**Objective:** 開発者として、Stock をカード表示用の値に変換する単一の部品が欲しい、なぜなら表示ロジックを view から分離し、境界値をテストで保証するためである

#### Acceptance Criteria
1. The StockCardPresenter shall 1 件の Stock を受け取り、カード partial が要求するインターフェース（`name` / `location_name` / `location_icon` / `image_url` / `remaining_label` / `expiry_label` / `expiry_tone` / `url`）を提供する。
2. The StockCardPresenter shall 基準日（today）を外部から注入可能とし、未指定時は `Date.current` を用いる。
3. The StockCardPresenter shall DB への問い合わせを行わず、渡された Stock とその関連オブジェクトのみから値を算出する。
4. The StockCardPresenter shall `name` として Stock に紐づく Item の名前を返す。

### Requirement 2: 場所表示
**Objective:** 利用者として、在庫がどこにあるかをカードで知りたい、なぜなら取りに行く場所を迷わないためである

#### Acceptance Criteria
1. When Stock に場所のみが設定されている, the StockCardPresenter shall 場所名を `location_name` として返す。
2. When Stock に場所と箱が設定されている, the StockCardPresenter shall 「場所名 / 箱名」の形式で返す。
3. When Stock に箱のみが設定され場所が未設定である, the StockCardPresenter shall 箱の所属場所を場所として扱う。
4. If 場所も箱も設定されていない, then the StockCardPresenter shall 「場所未設定」を返す。
5. Where 場所にアイコン名が設定されている, the StockCardPresenter shall そのアイコン名を `location_icon` として返し、未設定時は既定アイコンを返す。

### Requirement 3: 数量表示
**Objective:** 利用者として、残量を直感的な形で見たい、なぜなら補充の要否を素早く判断するためである

#### Acceptance Criteria
1. When 数量が整数である, the StockCardPresenter shall 小数点なしの整数で表示する（例: `3`）。
2. When 数量が 1 未満の 1/4・1/3・1/2・2/3・3/4 に相当する, the StockCardPresenter shall 分数で表示する（例: `0.25` → `1/4`）。
3. When 数量が整数部と上記の端数を持つ, the StockCardPresenter shall 帯分数で表示する（例: `1.5` → `1 1/2`）。
4. When 数量が上記以外の端数を持つ, the StockCardPresenter shall 末尾の 0 を除いた小数で表示する（例: `1.2` → `1.2`）。
5. When 数量が 0 である, the StockCardPresenter shall `0` を表示する。
6. Where Item に単位が設定されている, the StockCardPresenter shall 数量の後ろに単位を付けて表示する（例: `12ロール`）。

### Requirement 4: 期限表示
**Objective:** 利用者として、期限の近さを一目で知りたい、なぜなら期限切れによる廃棄を防ぐためである

#### Acceptance Criteria
1. If 期限が設定されていない, then the StockCardPresenter shall `expiry_label` に nil を返す。
2. When 期限が基準日より前である, the StockCardPresenter shall 「期限切れ」を返す。
3. When 期限が基準日と同日である, the StockCardPresenter shall 「今日まで」を返す。
4. When 期限が基準日より N 日後である, the StockCardPresenter shall 「残りN日」を返す。
5. The StockCardPresenter shall 期限の緊急度 `expiry_tone` を、期限切れ〜残り 3 日を `:danger`、残り 4〜7 日を `:warning`、それ以降を `:normal`、期限なしを nil として返す。
6. The Stock card partial shall `expiry_tone` に応じてデザイントークン由来の配色で期限バッジを表示する。

### Requirement 5: タップ可能なカード
**Objective:** 利用者として、カードのどこをタップしても詳細へ進みたい、なぜなら片手操作で迷わず操作するためである

#### Acceptance Criteria
1. The Stock card partial shall カード全体を覆うリンクを配置し、品名を含むアクセシブルネームを付与する。
2. The StockCardPresenter shall 詳細画面が未実装の間、`url` に `#` を返す（TICKET-008 で差し替え）。
3. When キーボードでカードのリンクにフォーカスする, the Stock card partial shall フォーカスリングを表示する。
4. The Stock card partial shall 「使った」ボタンをリンクより前面に維持し、タップがカード遷移と競合しないようにする。

### Requirement 6: ダミーデータによる複数表示
**Objective:** プロジェクト管理者として、実データ投入前にカードの見え方を確認したい、なぜなら UI を早期に検証するためである

#### Acceptance Criteria
1. When 利用者が `/stocks` を開く, the Stocks controller shall 複数件のダミー在庫をカードとして表示する。
2. The dummy stock data shall 期限切れ / 今日まで / 残り数日 / 期限なし、端数・整数・単位あり、場所のみ / 場所と箱 / 場所未設定の各パターンを含む。
3. The dummy stock data shall 未保存のモデルインスタンスで構成し、DB へのレコード問い合わせ・書き込みと seed に依存しない。
4. The Stocks controller shall 各ダミー在庫を StockCardPresenter で包んでから view に渡す。

### Requirement 7: 非機能・スコープ
**Objective:** 開発者として、規約と並行作業の境界を守りたい、なぜなら回帰と衝突を防ぐためである

#### Acceptance Criteria
1. The Stock card partial shall デザイントークン規約（共有のトークン静的検査）に違反しない。
2. The Stock card partial shall 表示文字列を ERB の既定エスケープで出力する。
3. The Rails application shall 本チケットでモデル・`db/`・layout・home の view とプレゼンタ（TICKET-003）・seed（TICKET-022）を変更しない。
4. The Rails application shall プレゼンタの境界値（期限切れ / 今日 / N 日 / 期限なし / 端数・0 数量 / 場所・箱の欠落）を単体テストで検証する。
