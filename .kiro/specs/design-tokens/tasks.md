# Implementation Plan

> 進め方: **TDD 厳守**。各 sub-task は Red（失敗テスト先行）→ Green（最小実装）→ Refactor の順に進める。テストは Docker（`zaikoban_test_a`）で実行する。

- [x] 1. デザイントークン定義元を TDD で作成する
- [x] 1.1 トークン値の単体テストを Red で追加する
  - カラーが FIX HTML と同じ 47 色であること、primary / secondary / surface / on-surface-variant の値、全値が小文字 6 桁 hex であることを検証する
  - 角丸 4 段階（DEFAULT / lg / xl / full）の値を検証する
  - フォントの順序（本文は Noto Sans JP 先頭、見出し・ラベルは Plus Jakarta Sans → Noto Sans JP、全て末尾 sans-serif、display は headline と同値）を検証する
  - 全定数と theme.extend 相当の構造が frozen であることを検証する
  - 定義元が未作成のため失敗することを確認する（Red）
  - _Requirements: 1.1, 1.2, 2.1, 2.2, 2.3, 3.1, 4.1, 4.2, 4.3, 9.1, 9.5_
- [x] 1.2 トークン定義元モジュールを実装し Green にする
  - FIX HTML の `tailwind.config` からカラー・角丸・フォントを転記し、frozen なデータとして公開する
  - Tailwind の theme.extend 形式（colors / borderRadius / fontFamily）で返すインターフェースを提供する
  - gem 追加や設定変更なしで autoload されることを確認する
  - _Requirements: 1.1, 1.2, 1.5, 2.1, 2.2, 2.3, 3.1, 4.1, 4.2, 4.3_

- [ ] 2. ビューヘルパを TDD で作成する
- [ ] 2.1 Tailwind 設定 JSON 生成のヘルパテストを Red で追加し、実装して Green にする
  - 出力が JSON としてパース可能で、トークン定義元の内容と等価であることを検証する
  - `<` などを含む値がスクリプト脱出しない形にエスケープされることを検証する
  - ヘルパを実装してテストを通す
  - _Requirements: 1.3, 1.4, 2.4, 3.2, 7.5, 9.2_
- [ ] 2.2 アイコンヘルパのテストを Red で追加し、実装して Green にする
  - 基本出力（material-symbols-outlined クラス、aria-hidden="true"、アイコン名テキスト）を検証する
  - 塗りつぶし指定で修飾クラスが付くこと、追加クラス・追加属性が反映されること、aria-hidden が上書きされないことを検証する
  - HTML 特殊文字がエスケープされること、空名で ArgumentError になることを検証する
  - ヘルパを実装してテストを通す
  - _Requirements: 5.4, 5.5, 5.6, 5.7, 5.8, 9.2_

- [ ] 3. レイアウトをトークン駆動に置き換える
- [ ] 3.1 レイアウトのトークン反映テストを Red で追加する
  - レスポンスにトークン由来の値（`on-surface-variant` とその値、borderRadius、headline フォント）が含まれることを検証する
  - body に bg-surface / text-on-surface / font-sans が付与されていることを検証する
  - Material Symbols 共通スタイル（既定軸・塗りつぶし修飾）が含まれることを検証する
  - 既存のレイアウトテスト（CDN / darkMode / script id / フォント link / CSRF・CSP / html 属性）が引き続き通ることを確認する
  - _Requirements: 2.4, 3.2, 4.4, 4.5, 5.1, 5.2, 5.3, 6.4, 7.1, 7.2, 7.3, 9.3_
- [ ] 3.2 Tailwind 設定とフォント読込を partial 化し Green にする
  - CDN 読込と tailwind.config 出力を partial に切り出し、theme.extend をヘルパ生成値で埋める（darkMode と script id は維持）
  - Google Fonts 読込と Material Symbols 共通スタイルを partial に切り出す（アイコンフォントは display=block）
  - body にトークンの背景色・文字色クラスを付与する
  - レイアウト本体から色・角丸・フォント値の直書きを除去する
  - _Requirements: 1.3, 1.4, 2.4, 3.2, 4.4, 4.5, 5.1, 5.2, 5.3, 6.4, 7.1, 7.2, 7.4, 7.5_

- [ ] 4. ホーム画面にトークンを適用する
- [ ] 4.1 直書き検出の静的スキャンテストとホーム適用の request テストを Red で追加する
  - ホームの view ファイル群にグレー系既定パレット・white/black 色クラス・任意値色・素のアイコン要素が無いことを検証する
  - ホームの全アイコンが aria-hidden を持ち、見出しが font-headline を使用することを request で検証する
  - 現行のホーム partial で失敗することを確認する（Red）
  - _Requirements: 4.6, 5.9, 6.1, 6.2, 6.3, 9.4, 9.5_
- [ ] 4.2 ホーム partial のクラスをトークンへ置換し Green にする
  - 配色をカラートークン（surface / on-surface / on-surface-variant / outline-variant / primary-fixed / secondary-container 等）へ置換する
  - カード・ボタンの角丸を角丸トークンに揃え、見出しを font-headline に変更する
  - 全アイコンをアイコンヘルパ経由にし、アクティブなナビ項目は塗りつぶし表示にする
  - data-testid と partial 構成を維持する
  - _Requirements: 3.3, 4.6, 5.9, 6.1, 6.2, 6.3, 6.5_

- [ ] 5. リファクタと最終確認
- [ ] 5.1 全テストを Green に保ったまま重複を整理し、steering を更新する
  - レイアウト・ヘルパ・partial の重複や不要な記述を整理する
  - tech.md にトークン定義元・アイコンヘルパ・font-display 非推奨の方針を追記する
  - _Requirements: 1.1, 4.3_
- [ ] 5.2 スコープ境界と手動 DoD を確認する
  - 差分に仮データ・導線・stocks 系・モデル・gem 追加・ダークモード配色が含まれないことを確認する
  - 外部リソース取得失敗時も 200 応答・本文可読であること、375px / 1280px で崩れないことを確認する（目視は PR で依頼）
  - _Requirements: 7.4, 8.1, 8.2, 8.3, 8.4, 8.5, 8.6_
