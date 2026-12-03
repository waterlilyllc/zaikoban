# 備蓄一覧のカード表示確認用ダミーデータ（TICKET-006）。
#
# 未保存の Stock / Item / Location / Box で組み立て、DB への読み書きや seed
# （TICKET-022）に依存しない。期限は today からの相対日付なので、表示パターン
# （期限切れ / 今日まで / 残りN日 / 期限なし）は日付によらず一定になる。
#
# DB からの取得（例: Stock.includes(:item, :location, box: :location).by_expiry）
# に置き換わった時点で削除する。
module DummyStocks
  module_function

  # @param today [Date] 期限の基準日
  # @return [Array<Stock>] 未保存の Stock
  def build(today: Date.current)
    fridge = Location.new(name: "冷蔵庫", icon: "kitchen")
    pantry = Location.new(name: "キッチン収納", icon: "kitchen")
    storage = Location.new(name: "納戸", icon: "inventory_2")
    rice_bin = Box.new(name: "米びつ", location: pantry)
    emergency_box = Box.new(name: "防災ボックス", location: storage)

    [
      stock("牛乳", nil, "0.25", today + 2, location: fridge),
      stock("卵", "個", "6", today, location: fridge),
      stock("ヨーグルト", nil, "1", today - 1, location: fridge),
      stock("お米", "kg", "2.5", today + 5, location: pantry, box: rice_bin),
      stock("保存水", "本", "12", today + 365, location: storage, box: emergency_box),
      stock("トイレットペーパー", "ロール", "8", nil, location: storage),
      stock("乾電池", "本", "0", nil)
    ]
  end

  def stock(name, unit, quantity, expires_on, location: nil, box: nil)
    Stock.new(item: Item.new(name:, unit:), quantity: BigDecimal(quantity), expires_on:, location:, box:)
  end
  private_class_method :stock
end
