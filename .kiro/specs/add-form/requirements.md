# Requirements Document

## Project Description (Input)
TICKET-011 追加フォーム（GitHub Issue #18）。新しい備蓄を登録するフォームを実装する。

コーディネーターの指示:
- `stocks#new` のプレースホルダを本物のフォームに置き換え、`create` を追加する。
- 入力項目
  - 名前: 品目名。正規化した名前で Item を検索し、無ければ作成する
  - 量: 0 以上の小数。単位も入力できる
  - 期限: 日付、任意
  - 場所: Location から選ぶ、任意
  - 箱: Box から選ぶ、任意。選んだ場所に属している必要がある
- 候補表示や新しい場所の追加（TICKET-013）、写真（TICKET-012）は対象外。ただし、フォームのレイアウトにそれぞれの差し込み口を残す。
- 登録処理はフォームオブジェクト（ActiveModel）にまとめ、Item の find-or-create と Stock の作成を 1 つのトランザクションで行う。
- 成功時は `item_path(item)` へリダイレクトし、「〇〇を登録しました」の notice トーストを出す。
- 失敗時は 422 で再表示し、アクセシブルなエラー概要と項目ごとのエラーを出す。

feature name: add-form

## Requirements

### Requirement 1: フォームの表示
**Objective:** 利用者として、備蓄を追加するフォームを開きたい
#### Acceptance Criteria
1. When `GET /stocks/new` にアクセスする, the Stocks controller shall 追加フォームを 200 で表示する。ページタイトルは「備蓄を追加 - 在庫番」とする。
2. The add form shall 名前・量・単位・期限・場所・箱の入力欄を持ち、それぞれに対応する `label` を付ける。
3. The add form shall 量に `inputmode="decimal"` を、期限に `type="date"` を使い、モバイルで入力しやすくする。
4. The add form shall 場所と箱を選択肢（select）で表示する。選択肢は名前順とし、「未設定」を既定値にする。箱は場所ごとにグループ化（optgroup）する。
5. The add form shall 写真（TICKET-012）と場所の追加（TICKET-013）の差し込み口をレイアウトに確保する。
6. The add form shall 備蓄一覧へ戻るリンクを持つ。
7. The add form shall CSRF トークンを含み、POST で `/stocks` に送信する。

### Requirement 2: 入力の検証
**Objective:** 利用者として、入力ミスを登録前に知りたい
#### Acceptance Criteria
1. If 名前が空（前後の空白、全角スペースを含めて除いた結果が空）である, then the StockRegistration shall 「名前を入力してください」とする。
2. If 名前が 100 文字を超える, then the StockRegistration shall エラーにする。
3. If 量が空・数値でない・負・1 億以上・小数第 3 位以下を含む, then the StockRegistration shall 量のエラーにする。
4. If 単位が 10 文字を超える, then the StockRegistration shall エラーにする。
5. If 期限が日付として解釈できない, then the StockRegistration shall 期限のエラーにする。期限が空の場合は期限なしとして受け付ける。
6. If 場所 / 箱の ID が存在しない, then the StockRegistration shall それぞれのエラーにする。
7. If 箱が選んだ場所に属していない, then the StockRegistration shall 箱のエラーにする。
8. When 箱だけが選ばれている, the StockRegistration shall 場所を箱の場所で補完する（Stock モデルの既存の振る舞い）。

### Requirement 3: 登録
**Objective:** 利用者として、同じ品目を重複させずに在庫を追加したい
#### Acceptance Criteria
1. When 入力が正しい, the StockRegistration shall 正規化した名前で既存の Item を探し、見つからなければ新しく作成してから Stock を作成する。
2. When 既存の Item を使う, the StockRegistration shall その Item のカテゴリ・目安などを変更しない。単位については、既存の Item に単位が未設定のときだけ入力値で補完する。
3. When 新しい Item を作成する, the StockRegistration shall 入力された単位を Item に保存する。
4. If Stock の作成に失敗する, then the StockRegistration shall 新しく作成した Item も取り消す（トランザクションでロールバックする）。
5. If 同時登録によって品目名の一意制約に違反する, then the StockRegistration shall 既存の Item を探し直して登録を続ける。

### Requirement 4: 結果の表示
#### Acceptance Criteria
1. When 登録に成功する, the Stocks controller shall `item_path(item)` へリダイレクトし、notice「〇〇を登録しました」を設定する。
2. If 登録に失敗する, then the Stocks controller shall 422 でフォームを再表示し、入力値を保持する。
3. If 登録に失敗する, then the add form shall `role="alert"` のエラー概要を表示する。概要には各エラーへのリンク（該当の入力欄へ移動するもの）を並べる。
4. If 項目にエラーがある, then the add form shall その入力欄に `aria-invalid="true"` を付け、`aria-describedby` でエラーメッセージと関連付ける。
5. The Stocks controller shall Strong Parameters で受け付ける項目を限定する。

### Requirement 5: 品質
#### Acceptance Criteria
1. The add form views shall デザイントークン規約（トークン検査）に違反せず、アイコンは `icon` ヘルパーで表示する。
2. The Rails application shall `config/routes.rb` の変更を stocks の 1 行にとどめ、items と shopping の view には触れない。
