# Requirements Document

## Project Description (Input)
TICKET-021 モデル定義（GitHub Issue #29）。家庭の備蓄管理アプリ在庫番の基本ドメインモデル（Item・Stock・Location・Box・ShoppingListItem）を定義する。マイグレーション・関連付け・基本カラム・バリデーション・モデルテストを TDD で実装する。後続チケット（詳細/内訳 TICKET-008/009、使う・補充・買い物 TICKET-010、追加フォーム TICKET-011、写真 TICKET-012、場所・箱 TICKET-013、買い物リスト TICKET-015〜017、状態表示 TICKET-019、seed TICKET-022）を支えるスキーマとし、MVP として最小限に保つ。View/Controller/Route/seed はスコープ外。feature name: domain-models

## Introduction

本仕様は、在庫番（Zaikoban）の中心ドメインである「備蓄アイテム」「在庫（内訳）」「収納場所・箱」「買い物リスト」を Active Record モデルとして定義するための要件を定める。対象は DB スキーマ（マイグレーション）・モデルの関連付け・バリデーション・最小限のドメインメソッド（集計・スコープ）とそのモデルテストであり、画面・コントローラ・ルーティング・seed は後続チケットで扱う。

要件は以下の後続チケットが追加のスキーマ変更なしに着手できることを目標とする：

- TICKET-005〜009（一覧・詳細・内訳表示）: 名前・合計量・直近期限・場所/箱別内訳
- TICKET-010（使う・補充・買い物）: 在庫数量の増減、買い物リスト追加
- TICKET-011 / 013（追加フォーム・場所/箱 UX）: 名前・量・期限・場所・箱の入力、既存候補
- TICKET-015〜017（買い物リスト）: 未購入 / 購入済みの区別と切替
- TICKET-019（状態表示）: 期限ラベル・在庫状態の判定材料
- TICKET-022（seed）: 上記を満たすサンプルデータを投入可能なこと

写真（TICKET-012）は Active Storage 導入を伴うため、本チケットではスキーマを追加しない。

## Requirements

### Requirement 1: 備蓄アイテム（Item）
**Objective:** 家庭の利用者として、備蓄している品目を名前・カテゴリで登録したい、なぜなら何を備蓄しているかを一覧で把握するためである

#### Acceptance Criteria
1. The Item model shall 名前（必須）・カテゴリ（必須）・単位（任意）・メモ（任意）・在庫少なめしきい値（任意）を保持する。
2. If 名前が空または空白のみで保存される, then the Item model shall 保存を拒否しバリデーションエラーを返す。
3. If 既存の Item と同じ名前（前後空白を除去後）で保存される, then the Item model shall 保存を拒否しバリデーションエラーを返す。
4. The Item model shall カテゴリとして「食品」「日用品」「飲料」「防災」「その他」のいずれかのみを受け付け、それ以外の値はバリデーションエラーとする。
5. When カテゴリが指定されずに Item が作成される, the Item model shall カテゴリを「その他」とする。
6. If 在庫少なめしきい値に負の値が指定される, then the Item model shall 保存を拒否する。
7. The Item model shall 名前の前後の空白を保存前に除去する。

### Requirement 2: 在庫（Stock）と内訳
**Objective:** 家庭の利用者として、同じ品目を複数の場所・箱・期限ごとに分けて記録したい、なぜなら「何がどこにどれだけあるか」を内訳で把握するためである

#### Acceptance Criteria
1. The Stock model shall 所属する Item（必須）・数量（必須）・賞味/使用期限（任意）・場所（任意）・箱（任意）を保持する。
2. The Item model shall 複数の Stock を持てる。
3. If 数量が空または負の値で保存される, then the Stock model shall 保存を拒否しバリデーションエラーを返す。
4. The Stock model shall 「1/4 残り」のような端数の数量（小数）を保持できる。
5. If 箱が指定され、その箱が指定された場所に属していない, then the Stock model shall 保存を拒否しバリデーションエラーを返す。
6. When 箱が指定され場所が未指定で Stock が保存される, the Stock model shall 箱の属する場所を場所として補完する。
7. When Item が削除される, the Item model shall 紐づく Stock をすべて削除する。

### Requirement 3: 収納場所（Location）と箱（Box）
**Objective:** 家庭の利用者として、在庫を「場所 > 箱」の階層で整理したい、なぜなら収納場所を素早く特定し、入力時に既存候補を再利用するためである

#### Acceptance Criteria
1. The Location model shall 名前（必須・一意）とアイコン名（任意）を保持する。
2. The Box model shall 所属する Location（必須）と名前（必須）を保持する。
3. If 同一 Location 内に同名の Box が保存される, then the Box model shall 保存を拒否する。
4. Where 異なる Location に属する, the Box model shall 同名の Box を許可する。
5. If Stock が紐づく Location または Box が削除される, then the Location / Box model shall 削除を拒否しエラーを返す。
6. If Box を持つ Location が削除される, then the Location model shall 削除を拒否しエラーを返す。
7. The Location / Box model shall 名前順で取得できる（入力候補のサジェスト用）。

### Requirement 4: 買い物リスト（ShoppingListItem）
**Objective:** 家庭の利用者として、不足している品目を買い物リストに追加し、購入済みをチェックしたい、なぜなら買い物時に何が必要かを即座に判断するためである

#### Acceptance Criteria
1. The ShoppingListItem model shall 名前（必須）・紐づく Item（任意）・数量（任意）・購入日時（任意）を保持する。
2. When Item に紐づけて名前未指定で ShoppingListItem が作成される, the ShoppingListItem model shall Item の名前を名前として補完する。
3. The ShoppingListItem model shall 購入日時が未設定のものを「未購入」、設定済みのものを「購入済み」として区別して取得できる。
4. When 購入済みにする操作が行われる, the ShoppingListItem model shall 購入日時を記録する。
5. When 未購入に戻す操作が行われる, the ShoppingListItem model shall 購入日時を消去する。
6. If 同じ Item に紐づく未購入の ShoppingListItem が既に存在する, then the ShoppingListItem model shall 重複登録を拒否する。
7. If 数量に 0 以下の値が指定される, then the ShoppingListItem model shall 保存を拒否する。
8. When 紐づく Item が削除される, the ShoppingListItem model shall 名前を保ったまま Item との紐づけを解除する。

### Requirement 5: 集計・状態判定の材料
**Objective:** 開発者として、一覧・詳細・状態表示の画面で必要な集計値をモデルから取得したい、なぜなら画面側にロジックを分散させないためである

#### Acceptance Criteria
1. The Item model shall 紐づく Stock の数量合計（合計量）を返す。Stock が無い場合は 0 を返す。
2. The Item model shall 紐づく Stock のうち最も近い期限（直近期限）を返す。期限を持つ Stock が無い場合は nil を返す。
3. When 在庫少なめしきい値が設定されている and 合計量がしきい値以下である, the Item model shall 在庫少なめであると判定する。
4. While 在庫少なめしきい値が未設定である, the Item model shall 合計量が 0 の場合のみ在庫少なめ（在庫切れ）と判定する。
5. The Stock model shall 指定日数以内に期限を迎える Stock を抽出するスコープと、期限の近い順に並べるスコープを提供する。

### Requirement 6: データ整合性と非機能
**Objective:** 開発者として、アプリ層のバリデーションに加えて DB レベルでも整合性を担保したい、なぜなら並行操作やバリデーション回避時にも不整合データを防ぐためである

#### Acceptance Criteria
1. The database schema shall 必須項目に NOT NULL 制約、参照に外部キー制約を設定する。
2. The database schema shall 一意性要件（Item 名・Location 名・Location 内の Box 名・Item ごとの未購入買い物項目）に一意インデックスを設定する。
3. The database schema shall 検索・並び替えに使う列（期限・カテゴリ・購入日時・外部キー）にインデックスを設定する。
4. The database schema shall `db/schema.rb` としてコミットされ、マイグレーションと一致している。
5. The model test suite shall すべての要件に対応するモデルテストを持ち、成功する。
6. The domain models shall 本チケットでは View / Controller / Route / seed を変更しない。
