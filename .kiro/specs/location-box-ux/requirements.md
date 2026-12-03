# Requirements Document

## Project Description (Input)
TICKET-013 場所・箱 UX（GitHub Issue #20）。追加フォームで場所と箱を入力しやすくする。対象は次の 3 点。
- 既存の候補を提示する（サジェスト）
- 新しい場所・箱を作る導線
- 入力補助 UI

コーディネーターの指示:
- 場所と箱の select をテキスト入力に変える。既存の名前を `<datalist>` で候補として出す。この方式は JS なしでも動き、モバイルでも使いやすい。
- 存在しない名前を入力した場合は、正規化した名前で Location / Box を探し、無ければ作成する。作成は在庫の登録と同じトランザクションで行う。Box は、選んだ場所または新しく作った場所の中で探す。
- 箱の候補を選んだ場所に絞る。これは小さなインラインスクリプトによる段階的な強化として実装する。JS が無い場合は、全部の箱を場所の名前付きで候補に出す。
- TICKET-011 のレビューで決まった、量の全角数字を半角に正規化する変更もここで行う。

feature name: location-box-ux

## Requirements

### Requirement 1: 候補の提示
**Objective:** 利用者として、登録済みの場所と箱を選ぶだけで入力したい
#### Acceptance Criteria
1. The add form shall 場所と箱をテキスト入力にする。それぞれに `label` を付け、補足文を `aria-describedby` で関連付ける。
2. The add form shall 場所の入力欄に、既存の場所の名前を名前順に並べた `datalist` を関連付ける。
3. The add form shall 箱の入力欄に、すべての箱の `datalist` を関連付ける。各候補の値は箱の名前、表示は「場所 / 箱」とする（JS なしの場合の表示）。
4. The add form shall 場所ごとの箱の `datalist` を用意する。それぞれの `datalist` には場所の名前を data 属性で持たせる。
5. Where JS が有効である, the add form shall 場所の入力値（前後の空白を除いたもの）が既存の場所と一致したとき、箱の候補をその場所の箱に切り替える。一致しなければ全部の箱の候補に戻す。
6. The add form shall 表示時のクエリ数を、場所や箱の件数によらず一定にする。

### Requirement 2: 新規作成
**Objective:** 利用者として、フォームを離れずに新しい場所や箱を追加したい
#### Acceptance Criteria
1. When 場所名が既存の場所と（正規化後に）一致する, the StockRegistration shall その場所を使う。
2. When 場所名が既存の場所と一致しない, the StockRegistration shall 新しい場所を作成する。
3. When 場所名と箱名が入力されている, the StockRegistration shall その場所の中で箱を探し、無ければその場所に新しい箱を作成する。
4. When 箱名だけが入力されていて、その名前の箱がちょうど 1 つある, the StockRegistration shall その箱と、その箱がある場所を使う。
5. If 箱名だけが入力されていて、その名前の箱が無い, then the StockRegistration shall 「新しい箱を作るときは場所も入力してください」とする。
6. If 箱名だけが入力されていて、その名前の箱が複数の場所にある, then the StockRegistration shall 「同じ名前の箱が複数の場所にあります。場所も入力してください」とする。
7. If 場所名・箱名が 50 文字を超える, then the StockRegistration shall エラーにする。
8. The StockRegistration shall 場所・箱・品目の作成と在庫の作成を 1 つのトランザクションで行い、在庫の作成に失敗したら新しく作った場所・箱・品目も残さない。
9. If 同時登録によって場所・箱の一意制約に違反する, then the StockRegistration shall 既存のものを探し直して登録を続ける。
10. When 登録に成功し、新しい場所や箱を作成した, the Stocks controller shall その旨を notice に含める（例:「サバ缶を登録しました（新しい場所「物置」を追加）」）。

### Requirement 3: 量の正規化
#### Acceptance Criteria
1. The StockRegistration shall 量の全角数字・全角ピリオド・全角マイナスを半角に正規化してから検証・保存する（例:「２．５」は 2.5）。

### Requirement 4: 品質
#### Acceptance Criteria
1. The add form shall 写真の差し込み口（TICKET-012）を維持する。
2. The add form views shall トークン検査に違反しない。
3. The Rails application shall routes を変更せず、items と shopping、home restock の view・presenter に触れない。
