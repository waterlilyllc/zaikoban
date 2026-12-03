class HomeDashboard
  # ホームの表示データを DB（Item / Stock / ShoppingListItem）から作るデータソース（TICKET-025）。
  #
  # HomeDashboard のデータソース契約（#summary / #expiring_stocks / #restock_items /
  # #unstored_stocks）を満たし、ActiveRecord を値オブジェクトに変換して返す。
  #
  # 件数とカードの抽出条件は備蓄一覧の絞り込み StockFilter（TICKET-019）を起点にするため、
  # ホームの件数と「すべて見る」（/stocks?filter=…）の一覧の件数は定義上一致する。
  # 一覧は 1 在庫行 = 1 カードなので、件数も在庫行の数で数える（在庫ありだけは品目数）。
  # クエリ数はデータ量に依らず一定（件数 4 + 期限カード + 補充カード 2 + しまい待ち）。
  class DatabaseSource
    EXPIRING_LIMIT = 2
    RESTOCK_LIMIT = 2
    UNSTORED_LIMIT = 1

    # 補充カードの並び替えに使う、品目ごとの在庫合計（StockFilter の restock と同じ式）
    STOCK_TOTAL_SQL = "COALESCE(SUM(stocks.quantity), 0)".freeze

    # @param today [Date] 期限の基準日（期限間近の範囲と残り日数に使う）
    def initialize(today: Date.current)
      @today = today
    end

    # @return [HomeDashboard::Summary]
    def summary
      Summary.new(
        in_stock_count: Item.where(id: Stock.group(:item_id).having("SUM(stocks.quantity) > 0").select(:item_id)).count,
        expiring_count: filtered("expiring").count,
        restock_count: filtered("restock").count,
        unstored_count: filtered("unstored").count
      )
    end

    # @return [Array<HomeDashboard::ExpiringStock>] 期限の近い順（期限切れを含む）に最大 EXPIRING_LIMIT 件
    def expiring_stocks
      filtered("expiring", Stock.includes(:item, :location, box: :location).by_expiry).limit(EXPIRING_LIMIT).map do |stock|
        ExpiringStock.new(
          id: stock.item_id, name: stock.item.name, quantity: stock.quantity, unit: stock.item.unit,
          location_name: location_name(stock), expires_on: stock.expires_on,
          days_left: ExpiryLabel.days_until(stock.expires_on, today: @today)
        )
      end
    end

    # @return [Array<HomeDashboard::RestockItem>] 在庫合計の少ない順（同じなら品名順）に最大 RESTOCK_LIMIT 品目
    def restock_items
      items = Item.where(id: filtered("restock").select(:item_id))
                  .left_joins(:stocks)
                  .group(:id)
                  .select("items.*", "#{STOCK_TOTAL_SQL} AS stock_total")
                  .order(Arel.sql("#{STOCK_TOTAL_SQL} ASC"), :name, :id)
                  .limit(RESTOCK_LIMIT)
                  .to_a
      listed = ShoppingListItem.unpurchased_item_ids(items.map(&:id))

      items.map do |item|
        RestockItem.new(id: item.id, name: item.name, quantity: item.stock_total.to_d,
                        threshold: item.low_stock_threshold || 0, unit: item.unit,
                        in_shopping_list: listed.include?(item.id))
      end
    end

    # @return [Array<HomeDashboard::UnstoredStock>] 登録の新しい順に最大 UNSTORED_LIMIT 件
    def unstored_stocks
      filtered("unstored", Stock.includes(:item).order(created_at: :desc, id: :desc)).limit(UNSTORED_LIMIT).map do |stock|
        UnstoredStock.new(id: stock.item_id, name: stock.item.name, quantity: stock.quantity, unit: stock.item.unit)
      end
    end

    private

    # 備蓄一覧の ?filter= と同じ絞り込み
    def filtered(key, relation = Stock.all)
      StockFilter.new(key, today: @today).call(relation)
    end

    # "押し入れ / 防災ボックス" / "冷蔵庫"。未設定は nil（値オブジェクトが「場所未設定」と表示する）
    def location_name(stock)
      name = LocationLabel.name(stock)
      name unless name == LocationLabel::UNSET
    end
  end
end
