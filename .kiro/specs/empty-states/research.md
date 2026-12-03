# Research & Gap Analysis — empty-states

## Summary
- **Feature**: `empty-states`
- **Discovery Scope**: Extension（既存の暫定空状態を統一する）
- **Key Findings**（既存の空状態）:

| 画面 | 現状 | testid |
|---|---|---|
| /stocks 備蓄なし | `stocks/_empty_state`（「まだ備蓄が登録されていません」「右下の＋ボタンから追加できます」、操作なし） | `stock-list-empty` |
| /stocks 0 件 | `stocks/_no_results`（検索語 or 条件名。両方のときは検索語だけを表示） | `stock-list-no-results` |
| /shopping_list | `_section` の `<p>`（文言のみ。両方空のときの案内なし） | `shopping-list-<key>-empty` |
| /items/:id | `_breakdown` の `<p>`「在庫はありません」（操作なし） | `item-breakdown-empty` |
| ホーム | `_section` の `<p>`「該当するものはありません」（全セクション同じ文） | `section-empty` |

  - 配色・形はそれぞれ少しずつ違う（`rounded-2xl p-8` / `rounded-xl p-4` / `rounded-2xl px-4 py-6`）。
  - 操作リンクは 44px に満たない（`py-2`）。
  - `StocksController#new` は `StockRegistration.new` を空で作る。`name` を受け取るのは 1 行の変更で済む（`StockRegistration` は ActiveModel の属性なので、`name:` を渡すだけ）。
  - ホームは現状 `DemoSource` で、空にならない。B さんの #54（実データ化）で空になり得るため、初回案内は view だけで判定する。判定はデータソースの契約にある `summary.in_stock_count` とセクションの配列で行い、presenter は変更しない。
  - `test/views/shared_token_usage_test.rb` が `app/views/shared/**/*.erb` を走査しているので、共通部品は自動でトークンスキャンの対象になる。

## Options
- **A: 各画面の文言だけを直す**。部品は統一されない。
- **B: `shared/_empty_state` を作り、各画面から locals で使う**（推奨）。testid は呼び出し側から渡し、既存のテストと契約を保つ。

## Risks
| リスク | 対策 |
|---|---|
| B さんの #54 がホームの view を変える | 変更は `_section` の空状態の分岐と、`index` への初回案内 1 行だけにする |
| C さんの TICKET-012 が追加フォームを変える | フォームの view には触れない。`StocksController#new` の 1 行（name の受け取り）だけにする |
| `name` パラメータの悪用 | 値はフォームの初期値として出すだけで、ERB がエスケープする。長さの検証は登録時のまま |

## Design Review（validate-design）
- **判定: GO**
- **指摘 1（対応済み）**: 空状態のタイトルを見出し（h3 など）にすると、呼び出し側の階層と衝突する。そのため `<p>` にし、見出しは各画面の構造に任せる。
- **指摘 2（対応済み）**: 既存の testid を共通部品の local として受け取り、既存テストとの契約を保つ。
- **指摘 3（許容）**: ホームの初回判定は view の条件式で行う。presenter に `empty?` を足すのが本来の形だが、B さんの #54 と衝突するため見送る。マージ後に presenter へ移すことを提案する。

## 実装検証（validate-impl）
- **判定: GO**（全体 785 runs / 2754 assertions、0 failures）
- 要件 1: `test/views/empty_state_test.rb`（7 件）と shared のトークンスキャンで確認。
- 要件 2〜6: `test/controllers/empty_states_test.rb`（16 件）で確認。空の DB は、必要なテストの中で `empty_database!` を呼んで作る。
- ホームの文言を「<セクション名>はありません」に変えた。そのため、#54 の既存テスト（`home_display_test` / `home_real_data_test`）の期待値を `/はありません/` に更新した。
- 残課題: ホームの初回判定は view の条件式にある。`HomeDashboard#first_run?` などへの移動を提案する。
