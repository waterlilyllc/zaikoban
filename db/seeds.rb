# デモ・開発用データを投入する（TICKET-022）。
# データ定義と投入ロジックは lib/demo_seed.rb を参照。
#
# - 冪等: 何度実行しても同じ状態になる（定義レコードは定義値に戻り、定義外レコードは変更しない）
# - 期限は実行日（Date.current）からの相対日数
# - production では ALLOW_DEMO_SEED=1 を指定しない限り実行しない
result = DemoSeed.call
puts "デモデータを投入しました（投入後の総件数）: #{result.summary}"
