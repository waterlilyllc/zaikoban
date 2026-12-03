# アイテム詳細の内訳を「場所 → 箱 → 在庫」のまとまりにする（TICKET-009）。
#
# 渡された在庫（location / box / box.location 読み込み済み）だけから計算し、DB へは問い合わせない。
# そのため並び順も SQL のスコープ（Location.ordered / Box.ordered / Stock.by_expiry）と同じ規則を
# メモリ上で再現する。
#
#   - 場所: 名前 → id の順。場所も箱も無い在庫は「場所未設定」のまとまりにして最後に置く
#   - 在庫の場所は LocationLabel.location_of（場所が無ければ箱の所属場所）
#   - 箱: 場所の中で名前 → id の順。箱に入っていない在庫は場所の直下（stocks）に置く
#   - 在庫: 期限の近い順、期限なしは最後、同順位は id 順
#   - 小計: まとまりの中の全在庫（箱の中を含む）の数量合計を QuantityLabel（分数表記）で表す
class ItemBreakdown
  UNSET_KEY = "unset".freeze

  # 在庫 1 件（items/_breakdown_stock の locals `stock`）
  # @!attribute stock_id [Integer, nil]
  # @!attribute quantity_label [String]
  # @!attribute expires_on [Date, nil]
  # @!attribute expiry_badge [StockStatus::Badge, nil] 期限なしは nil
  # @!attribute item_name [String, nil] 品名（行の操作ボタンのアクセシブルな名前用、TICKET-010）
  # @!attribute place_name [String] "場所 / 箱" / "場所" / "場所未設定"（同上）
  # @!attribute empty [Boolean] 数量 0（「使う」を非活性表示にする）
  StockEntry = Data.define(:stock_id, :quantity_label, :expires_on, :expiry_badge, :item_name, :place_name, :empty) do
    def empty?
      empty
    end
  end

  # 箱のまとまり（items/_breakdown_box の locals `box`）
  # @!attribute key [String] 見出し id 用の一意な値
  # @!attribute name [String]
  # @!attribute subtotal_label [String]
  # @!attribute stocks [Array<StockEntry>]
  BoxGroup = Data.define(:key, :name, :subtotal_label, :stocks)

  # 場所のまとまり（items/_breakdown_location の locals `row`）
  # @!attribute key [String] 場所の id、場所未設定は "unset"
  # @!attribute name [String]
  # @!attribute icon [String] Material Symbols のアイコン名
  # @!attribute subtotal_label [String] 箱の中を含む合計
  # @!attribute stocks [Array<StockEntry>] 箱に入っていない在庫
  # @!attribute boxes [Array<BoxGroup>]
  LocationGroup = Data.define(:key, :name, :icon, :subtotal_label, :stocks, :boxes) do
    def unset?
      key == UNSET_KEY
    end
  end

  # @param stocks [Enumerable<Stock>]
  # @param unit [String, nil] 品目の単位
  # @param today [Date] 期限計算の基準日
  # @param item_name [String, nil] 品名（StockEntry#item_name）
  def initialize(stocks, unit:, today: Date.current, item_name: nil)
    @stocks = stocks.to_a
    @unit = unit
    @today = today
    @item_name = item_name
  end

  # @return [Array<LocationGroup>]
  def groups
    @groups ||= stocks.group_by { |stock| LocationLabel.location_of(stock) }
                      .sort_by { |location, _| location_sort_key(location) }
                      .map { |location, location_stocks| build_location_group(location, location_stocks) }
  end

  def empty?
    groups.empty?
  end

  private

  attr_reader :stocks, :unit, :today, :item_name

  # 場所未設定（nil）は最後
  def location_sort_key(location)
    location ? [0, location.name.to_s, location.id.to_i] : [1, "", 0]
  end

  def build_location_group(location, location_stocks)
    boxed, boxless = location_stocks.partition(&:box)

    LocationGroup.new(
      key: location ? key_for(location) : UNSET_KEY,
      name: location ? location.name : LocationLabel::UNSET,
      icon: location&.icon.presence || LocationLabel::DEFAULT_ICON,
      subtotal_label: subtotal_label(location_stocks),
      stocks: entries(boxless),
      boxes: build_box_groups(boxed)
    )
  end

  def build_box_groups(boxed_stocks)
    boxed_stocks.group_by(&:box)
                .sort_by { |box, _| [box.name.to_s, box.id.to_i] }
                .map do |box, box_stocks|
                  BoxGroup.new(key: key_for(box), name: box.name, subtotal_label: subtotal_label(box_stocks), stocks: entries(box_stocks))
                end
  end

  def entries(group_stocks)
    group_stocks.sort_by { |stock| [stock.expires_on ? 0 : 1, stock.expires_on || Date.new, stock.id.to_i] }
                .map { |stock| build_entry(stock) }
  end

  def build_entry(stock)
    StockEntry.new(
      stock_id: stock.id,
      quantity_label: QuantityLabel.call(stock.quantity, unit, fractions: true),
      expires_on: stock.expires_on,
      expiry_badge: StockStatus.expiry_badge(ExpiryLabel.days_until(stock.expires_on, today:)),
      item_name:,
      place_name: LocationLabel.name(stock),
      empty: !stock.quantity.to_d.positive?
    )
  end

  def subtotal_label(group_stocks)
    QuantityLabel.call(group_stocks.sum { |stock| stock.quantity.to_d }, unit, fractions: true)
  end

  # 未保存のモデル（id なし）でも一意になるようにする
  def key_for(record)
    (record.id || record.object_id).to_s
  end
end
