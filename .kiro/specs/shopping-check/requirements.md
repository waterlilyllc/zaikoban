# Requirements Document

## Project Description (Input)
TICKET-016 買い物チェックUI（GitHub Issue #23）。買い物リスト画面の各項目に、購入済み / 未購入を切り替えるアクセシブルなトグル（button_to + aria-pressed、タップ領域 44px 以上）を追加する。サーバ側は mark_purchased! / mark_unpurchased! を使い、JS なしの POST-redirect-GET で /shopping_list に戻り、TICKET-020 の flash トーストで結果を通知する。存在しない id は 404、CSRF 保護、未購入の一意制約（同一 Item の未購入は 1 件）に違反する戻しは alert トーストで 500 にしない。購入時の在庫補充はしない（TICKET-017/010）。routes.rb は既存行への最小差分。feature name: shopping-check

## Introduction

本仕様は、TICKET-015 で追加した買い物リスト画面（`/shopping_list`）に、項目の購入状態を切り替えるチェック操作を追加する。product.md の「最小操作で完了（1〜2 タップ）」と「モバイル優先」に従い、各項目の 1 タップで購入済み / 未購入を切り替えられるようにする。JavaScript を使わず、フォーム送信 → リダイレクト → 再表示（POST-redirect-GET）で完結させ、結果は TICKET-020 のトーストで知らせる。

購入に伴う在庫（Stock）への補充は対象外とする（TICKET-017 / TICKET-010）。

完了条件（Issue #23）: チェックで購入済みになる。

## Requirements

### Requirement 1: 購入済みにする
**Objective:** 買い物中の利用者として、買ったものを 1 タップで購入済みにしたい、なぜなら残りの買うものだけに集中するためである

#### Acceptance Criteria
1. When 利用者が未購入項目のチェック操作を送信する, the Shopping Check feature shall その項目を購入済み（購入日時 = 現在時刻）にする。
2. When 購入済みにした, the Shopping Check feature shall 買い物リスト画面へリダイレクトし、「<品名>を購入済みにしました」という通知トーストを表示する。
3. While 項目がすでに購入済みである, when 購入済みにする操作が再送信される, the Shopping Check feature shall 購入日時を変更せず、エラーにせず買い物リスト画面へ戻す（二重送信に対して冪等）。
4. The Shopping Check feature shall 購入済みにする際に在庫（Stock）を作成・変更しない。

### Requirement 2: 未購入に戻す
**Objective:** 利用者として、誤ってチェックした項目を未購入に戻したい、なぜなら買い忘れを防ぐためである

#### Acceptance Criteria
1. When 利用者が購入済み項目のチェック操作を送信する, the Shopping Check feature shall その項目を未購入（購入日時なし）に戻す。
2. When 未購入に戻した, the Shopping Check feature shall 買い物リスト画面へリダイレクトし、「<品名>を未購入に戻しました」という通知トーストを表示する。
3. While 項目がすでに未購入である, when 未購入に戻す操作が再送信される, the Shopping Check feature shall 状態を変えず、エラーにせず買い物リスト画面へ戻す。
4. If 同じ品目（Item）の未購入項目が既に存在するため未購入に戻せない, then the Shopping Check feature shall 項目を購入済みのまま変更せず、買い物リスト画面へリダイレクトして理由を示す警告トーストを表示する（サーバーエラーにしない）。

### Requirement 3: ルーティングと異常系
**Objective:** 運用者として、状態切替を安全で予測可能な HTTP インターフェースで提供したい、なぜなら誤操作や不正なリクエストでデータを壊さないためである

#### Acceptance Criteria
1. The routing shall 購入状態の切替を、買い物リスト項目に対する RESTful な操作（購入済みにする / 未購入に戻すを別々の HTTP メソッド）として提供し、既存ルートを維持する。
2. If 存在しない項目 id が指定される, then the Shopping Check feature shall HTTP 404 を返し、どの項目も変更しない。
3. If 正当な CSRF トークンを持たない状態変更リクエストを受け取る, then the Shopping Check feature shall 処理を拒否し、項目を変更しない。
4. The Shopping Check feature shall 状態変更を GET リクエストでは受け付けない。
5. When 状態変更が完了または拒否された, the Shopping Check feature shall 303 See Other で買い物リスト画面へリダイレクトし、操作した項目の位置（アンカー）へ戻す。

### Requirement 4: チェック操作の UI
**Objective:** モバイル利用者として、片手で確実に押せて状態が一目で分かるチェックを使いたい、なぜなら買い物中に素早く操作するためである

#### Acceptance Criteria
1. The Shopping List screen shall 各項目（未購入・購入済みの両方）にチェック操作のボタンを表示する。
2. The Shopping List screen shall チェック操作のボタンを JavaScript なしで動作するフォーム送信として提供する。
3. The Shopping List screen shall 未購入項目のボタンは購入済みにする操作、購入済み項目のボタンは未購入に戻す操作を送信する。
4. The Shopping List screen shall チェック操作のボタンのタップ領域を 44px × 44px 以上にする。
5. The Shopping List screen shall 購入済み項目をチェック済みアイコンと打ち消し線、未購入項目を未チェックのアイコンで表示し、状態の違いを色だけに依存させない。
6. The Shopping List screen shall チェック操作のボタンにデザイントークンの配色とアイコンヘルパーのみを使い、トークンスキャンに適合させる。

### Requirement 5: アクセシビリティ
**Objective:** 支援技術の利用者として、各チェックが何を操作し今どの状態かを知りたい、なぜなら画面を見ずに買い物リストを操作するためである

#### Acceptance Criteria
1. The Shopping List screen shall チェック操作のボタンを、品名を含む一定のアクセシブルな名前を持つトグルボタンとして提供し、購入状態を押下状態（pressed / not pressed）で伝える。
2. The Shopping List screen shall チェック操作のボタン内のアイコンを支援技術から隠す。
3. The Shopping List screen shall チェック操作のボタンにキーボードフォーカス時のフォーカスリングを表示する。
4. When 操作が完了した, the Shopping Check feature shall 結果をトースト（通知は polite、警告は即時）で支援技術に伝える。
