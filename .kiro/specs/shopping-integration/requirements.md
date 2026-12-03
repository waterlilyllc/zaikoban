# Requirements Document

## Project Description (Input)
TICKET-017 買い物連携（GitHub Issue #24）。他画面から買い物リストへ追加する POST /shopping_list（shopping_list_items#create、item_id と任意の数量）を追加し、未購入が既にあれば重複させず「〇〇はすでに買い物リストにあります」で戻す（RecordNotUnique の競合も同扱い）。品名は Item から補完、未知の item は 404、CSRF、redirect_back_or_to（303）+ トースト「〇〇を買い物リストに追加しました」。アイテム詳細の「買い物に追加」ボタンを button_to で有効化し、未購入が既にあれば「買い物リストに追加済み」（/shopping_list へのリンク）を表示。ホームの補充カードにも「買い物に追加」を付け、デモデータ（id なし）では出さない。RestockItem に in_shopping_list を追加し将来の実データソースが埋められる形にする。「追加済み」判定は N+1 を避ける。使う / 補充は非活性のまま。feature name: shopping-integration

## Introduction

本仕様は、品目（Item）を他画面から買い物リストへ追加する導線と、その状態表示を定める。product.md の「買い物リストとの連携（不足→買い物）」と「最小操作で完了（1〜2 タップ）」を満たすことが目的である。追加の窓口は 1 つ（`POST /shopping_list`）とし、アイテム詳細とホームの補充カードから JavaScript なしのフォーム送信で使う。同じ品目の未購入項目は 1 件という既存の制約（TICKET-021）を守り、重複させずに「すでにある」ことを利用者に伝える。

対象外: 使う / 補充（TICKET-010）、購入時の在庫補充、ホームの実データ化。

完了条件（Issue #24）: 他画面から買い物リストへ追加でき、追加済みの状態が分かる。

## Requirements

### Requirement 1: 買い物リストへの追加
**Objective:** 在庫番の利用者として、足りない品目をその場で買い物リストに追加したい、なぜなら買い忘れを防ぐためである

#### Acceptance Criteria
1. When 利用者が品目を指定して追加操作を送信する, the Shopping Integration feature shall その品目に紐づく未購入の買い物リスト項目を作成し、品名を品目から補完する。
2. Where 数量が指定されている, the Shopping Integration feature shall 項目にその数量を記録する。Where 数量が指定されていない, the Shopping Integration feature shall 数量を未設定のまま作成する。
3. When 追加した, the Shopping Integration feature shall 303 で操作元の画面（不明な場合は買い物リスト画面）へ戻し、「<品名>を買い物リストに追加しました」という通知トーストを表示する。
4. The Shopping Integration feature shall 追加時に在庫（Stock）を作成・変更しない。

### Requirement 2: 重複の防止
**Objective:** 利用者として、同じ品目を何度押しても買い物リストが重複しないようにしたい、なぜなら買い物時に混乱しないためである

#### Acceptance Criteria
1. If 指定された品目の未購入項目が既に存在する, then the Shopping Integration feature shall 新しい項目を作成せず、操作元の画面へ戻して「<品名>はすでに買い物リストにあります」という通知トーストを表示する。
2. If 同時送信の競合でデータベースの一意制約に違反する, then the Shopping Integration feature shall サーバーエラーにせず、要件 2.1 と同じ応答を返す。
3. While 同じ品目の項目が購入済みのみである, when 追加操作が送信される, the Shopping Integration feature shall 新しい未購入項目を作成する。

### Requirement 3: 異常系とセキュリティ
**Objective:** 運用者として、不正なリクエストでデータが壊れないようにしたい

#### Acceptance Criteria
1. If 存在しない品目が指定される, then the Shopping Integration feature shall HTTP 404 を返し、項目を作成しない。
2. If 品目が指定されない, then the Shopping Integration feature shall HTTP 400 を返し、項目を作成しない。
3. If 数量が不正（0 以下・数値でない）, then the Shopping Integration feature shall 項目を作成せず、操作元の画面へ戻して警告トーストを表示する。
4. If 正当な CSRF トークンを持たない追加リクエストを受け取る, then the Shopping Integration feature shall 処理を拒否し、項目を作成しない。
5. The Shopping Integration feature shall 操作元への戻り先を同一ホストに限定する（外部サイトへのリダイレクトをしない）。
6. The routing shall 追加操作を買い物リストのリソースに対する作成（POST /shopping_list）として提供し、既存ルートを維持する。

### Requirement 4: アイテム詳細からの追加
**Objective:** 利用者として、品目の詳細を見ながら買い物リストに追加したい

#### Acceptance Criteria
1. While 品目に未購入の買い物リスト項目が無い, the Item Detail screen shall 「買い物に追加」を、JavaScript なしで動作する有効なボタンとして表示する。
2. While 品目に未購入の買い物リスト項目がある, the Item Detail screen shall 追加ボタンの代わりに「買い物リストに追加済み」をアイコン付きで表示し、買い物リスト画面へのリンクにする。
3. The Item Detail screen shall 「使う」「補充」を引き続き非活性（準備中）のまま表示する。
4. The Item Detail screen shall 追加済みかどうかの判定を、在庫件数に依らない一定のクエリ数で行う。

### Requirement 5: ホームの補充カードからの追加
**Objective:** 利用者として、補充が必要な品目をホームからすぐ買い物リストに追加したい

#### Acceptance Criteria
1. Where 補充カードが保存済みの品目を指す, the Home screen shall カードに「買い物に追加」の操作を表示する。
2. Where 補充カードが保存済みの品目を指さない（デモデータ）, the Home screen shall 追加の操作を表示しない。
3. Where 補充カードの品目が既に買い物リストにある, the Home screen shall 追加の操作の代わりに「追加済み」の状態を表示する。
4. The Home screen shall 追加の操作をカードのリンクの外に置き、操作要素を入れ子にしない。
5. The Home screen data contract shall 補充カードの値に「買い物リストに入っているか」を持たせ、将来の実データソースがまとめて（品目数に依らないクエリ数で）埋められるようにする。

### Requirement 6: 操作の UI とアクセシビリティ
**Objective:** モバイル・支援技術の利用者として、追加の操作と状態を確実に把握したい

#### Acceptance Criteria
1. The Shopping Integration UI shall 追加ボタンに品名が分かるアクセシブルな名前を付ける（同じ画面に複数ある場合に区別できる）。
2. The Shopping Integration UI shall 追加ボタンと「追加済み」リンクのタップ領域を高さ 44px 以上にし、フォーカスリングを表示する。
3. The Shopping Integration UI shall アイコンを支援技術から隠し、状態は文字で伝える。
4. The Shopping Integration UI shall デザイントークンの配色とアイコンヘルパーのみを使い、トークンスキャンに適合させる。
