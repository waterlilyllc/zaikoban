class HomeDashboard
  # デモ表示用の固定データソース（TICKET-003）。DB・seeds・フィクスチャを使わない。
  #
  # HomeDashboard のデータソース契約（#summary / #expiring_stocks /
  # #restock_items / #unstored_stocks）を満たす。実データに切り替えるときは、
  # 同じ契約を満たす別のデータソースを HomeController で渡す。
  class DemoSource
    # デモの「在庫あり」件数（カードとして表示しない品目も含む想定の総数）
    IN_STOCK_COUNT = 24

    # id は詳細画面へのリンク用の固定値（詳細はプレースホルダで DB を見ないため、不透明な値でよい）。

    # 期限データ。期限日は基準日からの相対日数で持ち、いつ見ても同じ表示になるようにする。
    EXPIRING = [
      { id: 1, name: "牛乳", quantity: 1, unit: "本", location_name: "冷蔵庫", days_from_today: 2 },
      { id: 2, name: "レトルトカレー", quantity: 3, unit: "個", location_name: "キッチン棚", days_from_today: 12 }
    ].freeze

    RESTOCK = [
      { id: 3, name: "トイレットペーパー", quantity: 2, threshold: 6, unit: "ロール" },
      { id: 4, name: "ミネラルウォーター 2L", quantity: 1, threshold: 6, unit: "本" }
    ].freeze

    UNSTORED = [
      { id: 5, name: "ティッシュペーパー", quantity: 5, unit: "箱" }
    ].freeze

    # @param today [Date] 期限日の基準日
    def initialize(today: Date.current)
      @today = today
    end

    # @return [HomeDashboard::Summary]
    def summary
      Summary.new(
        in_stock_count: IN_STOCK_COUNT,
        expiring_count: EXPIRING.size,
        restock_count: RESTOCK.size,
        unstored_count: UNSTORED.size
      )
    end

    # @return [Array<HomeDashboard::ExpiringStock>]
    def expiring_stocks
      EXPIRING.map do |attrs|
        days = attrs[:days_from_today]
        ExpiringStock.new(**attrs.except(:days_from_today), expires_on: @today + days, days_left: days)
      end
    end

    # @return [Array<HomeDashboard::RestockItem>]
    def restock_items
      RESTOCK.map { |attrs| RestockItem.new(**attrs) }
    end

    # @return [Array<HomeDashboard::UnstoredStock>]
    def unstored_stocks
      UNSTORED.map { |attrs| UnstoredStock.new(**attrs) }
    end
  end
end
