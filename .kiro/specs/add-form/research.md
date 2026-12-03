# Research & Gap Analysis — add-form

## Summary
- **既存資産**:
  - `Item`: 名前は `NormalizesName` で正規化し、一意（unique index あり）。`unit` を持つ。
  - `Stock`: quantity は decimal(10,2) で 0 以上。`fill_location_from_box` で箱から場所を補完し、`box_must_belong_to_location` で箱と場所の不一致を検証する。
  - `Location.ordered` / `Box.ordered` がある。
  - トースト（flash の notice / alert）がある。
  - `focus_ring_class`、トークン検査（`ViewTokenUsage`）がある。
- **ギャップ**:
  - `stocks#new` はプレースホルダのままで、`create` が無い。
  - フォームオブジェクトの置き場所が無い（`app/forms` は新設する）。
  - 日本語の i18n 設定が無い（ロケールは en のみ）。

## Decisions
1. **`StockRegistration` を `app/forms/` に置く**
   - `ActiveModel::Model` と `ActiveModel::Attributes` で作る。
   - `model_name` は `Stock` として扱い、`form_with model:` が `params[:stock]` と `POST /stocks` を使うようにする。
2. **エラーメッセージ**
   - ロケールは en のままなので、メッセージを日本語の完全な文で直接持たせる（例: 「量は 0 以上の数で入力してください」）。
   - view では `full_message` ではなく `message` を表示する。
   - i18n の導入は、全体に影響するため対象外とする。
3. **入力値の扱い**
   - 量と期限は、検証のために文字列のまま受け取る。
   - 量は `BigDecimal(str, exception: false)` で変換する。全角数字は対象外（`inputmode="decimal"` で半角の入力を促す）。
   - 期限は `Date.iso8601` で変換する（`type="date"` の値は ISO 形式）。
4. **単位**
   - 新しい Item には入力された単位を保存する。
   - 既存の Item の単位は上書きしない。未設定のときだけ補完する。単位が食い違うと既存の在庫の表示が変わってしまうため。
   - 欄の下に補足を出す（「すでにある品目は登録済みの単位を使います」）。
5. **トランザクション**
   - `ActiveRecord::Base.transaction` の中で、Item の find-or-create と `Stock#save!` を行う。
   - `RecordInvalid` が起きたらエラーをフォームへ写し、ロールバックする。
   - Item の作成で `RecordNotUnique` が起きた場合（同時登録）は、1 回だけ `find_by` で探し直す。
6. **場所と箱の検証**
   - ID の存在はフォームオブジェクトで確認する。
   - 箱と場所の不一致は Stock モデルの検証結果を `box_id` のエラーとして写す。あわせて、フォームでも事前に判定して日本語のメッセージを出す。
7. **成功時の遷移先 `item_path(item)`**
   - A の PR #44（TICKET-008、`resources :items, only: :show`）が前提になる。
   - #44 の取り込み後にリベースして実装する。
8. **差し込み口**
   - 写真: フォームの先頭に `data-slot="photo"` の枠（`aria-hidden`、TICKET-012）を置く。
   - 場所の追加: 場所の select の直後に `data-slot="new-location"`（TICKET-013）を置く。
   - いずれも中身は空のコメントのみとする。

## Risks
| リスク | 緩和策 |
|--------|--------|
| #44 と routes / StocksController / プレースホルダのテストで競合する | #44 のマージを待ってからリベースする。routes の差分は stocks の 1 行にとどめる |
| 既存の Item に別の単位で登録される | 既存の Item の単位は変更しないことを補足文で明示する |
| 同時登録で品目名の一意制約に違反する | RecordNotUnique のとき 1 回だけ探し直す |

## Design Review（validate-design 結果）
**判定: GO**
- 指摘: 期限の過去日を許すか → 許す（期限切れの在庫も記録できる必要があるため）。
- 指摘: 量 0 を許すか → 許す（モデルの規則 ≥ 0 と一致させ、在庫なしの記録として使える）。

## Implementation Validation（validate-impl 結果）
**判定: GO**
- 要件 1〜5 をテストで確認した。
  - フォームオブジェクトの単体テスト: 検証の境界、正規化した名前での再利用、単位の扱い、ロールバック、一意制約違反時の再試行。
  - 統合テスト: 表示、label の対応、モバイル向けの入力、select と optgroup、差し込み口、CSRF、成功時のリダイレクトとトースト、422 とエラー概要、aria-invalid / aria-describedby、Strong Parameters、400、エスケープ、クエリ数が固定であること。
- #44（`resources :items`）の取り込み後にリベースし、成功時の遷移先を `item_path(item)` にした。
- routes の差分は stocks の 1 行（`create` の追加）のみ。items と shopping の view には差分なし。
- 追加で、コーディネーター指示により未使用の `StockCardPresenter#expiry_label` / `#expiry_tone` を削除した。
- 残課題（スコープ外）
  - 全角数字の量（例「２」）は「数字で入力してください」になる。`inputmode=decimal` で半角の入力を促している。正規化は必要になったら追加する。
  - 箱の選択肢は場所を選んでも絞り込まない（JS なし）。不一致はサーバー側で検証する。動的な絞り込みは TICKET-013 で検討する。
