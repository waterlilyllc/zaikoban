require "test_helper"

# TICKET-009: 内訳を場所 → 箱 → 在庫にまとめる
class ItemBreakdownTest < ActiveSupport::TestCase
  TODAY = Date.new(2026, 12, 3)

  # 未保存のモデルで組み立てる（DB を使わない）。id は並びの第 2 キー確認用に任意で与える
  def location(name, icon: nil, id: nil)
    Location.new(id:, name:, icon:)
  end

  def box(name, location, id: nil)
    Box.new(id:, name:, location:)
  end

  def stock(quantity: 1, expires_on: nil, location: nil, box: nil, id: nil)
    Stock.new(id:, item: Item.new(name: "牛乳", unit: "本"), quantity:, expires_on:, location:, box:)
  end

  def breakdown(stocks, unit: "本")
    ItemBreakdown.new(stocks, unit:, today: TODAY)
  end

  test "no stocks yields no groups" do
    result = breakdown([])

    assert_empty result.groups
    assert_predicate result, :empty?
  end

  test "a single stock yields one location group with one entry" do
    fridge = location("冷蔵庫", icon: "kitchen", id: 1)
    result = breakdown([stock(quantity: 2, expires_on: TODAY + 2, location: fridge, id: 10)])

    assert_not_predicate result, :empty?
    assert_equal 1, result.groups.size
    group = result.groups.first
    assert_equal "1", group.key
    assert_equal "冷蔵庫", group.name
    assert_equal "kitchen", group.icon
    assert_equal "2本", group.subtotal_label
    assert_empty group.boxes
    assert_not_predicate group, :unset?
    entry = group.stocks.sole
    assert_equal 10, entry.stock_id
    assert_equal "2本", entry.quantity_label
    assert_equal TODAY + 2, entry.expires_on
    assert_equal StockStatus.expiry_badge(2), entry.expiry_badge
  end

  test "same-named locations are ordered by id" do
    names_and_keys = breakdown([stock(location: location("棚", id: 9)), stock(location: location("棚", id: 3))]).groups.map(&:key)

    assert_equal %w[3 9], names_and_keys
  end

  test "location groups are ordered by name" do
    pantry = location("パントリー", id: 2)
    closet = location("押し入れ", id: 3)
    fridge = location("冷蔵庫", id: 1)

    names = breakdown([stock(location: fridge), stock(location: pantry), stock(location: closet)]).groups.map(&:name)

    assert_equal %w[パントリー 冷蔵庫 押し入れ].sort, names
  end

  test "stocks without location and box go into a 場所未設定 group placed last" do
    fridge = location("冷蔵庫", id: 1)
    groups = breakdown([stock(quantity: 3), stock(location: fridge)]).groups

    assert_equal ["冷蔵庫", "場所未設定"], groups.map(&:name)
    unset = groups.last
    assert_predicate unset, :unset?
    assert_equal "unset", unset.key
    assert_equal LocationLabel::DEFAULT_ICON, unset.icon
    assert_equal "3本", unset.subtotal_label
    assert_empty unset.boxes
  end

  test "location without icon uses the default icon" do
    assert_equal "location_on", breakdown([stock(location: location("押し入れ", id: 1))]).groups.first.icon
  end

  test "boxed stocks are grouped by box under their location, ordered by name" do
    closet = location("押し入れ", id: 1)
    disaster = box("防災ボックス", closet, id: 20)
    winter = box("冬物ケース", closet, id: 21)

    group = breakdown([
      stock(quantity: 12, location: closet, box: disaster),
      stock(quantity: 2, location: closet, box: winter),
      stock(quantity: 6, location: closet, box: disaster)
    ]).groups.sole

    assert_equal %w[冬物ケース 防災ボックス], group.boxes.map(&:name)
    assert_equal %w[21 20], group.boxes.map(&:key)
    assert_equal %w[2本 18本], group.boxes.map(&:subtotal_label)
    assert_equal "20本", group.subtotal_label
    assert_empty group.stocks
  end

  test "boxless stocks of a location sit directly under the location next to its boxes" do
    pantry = location("パントリー", icon: "shelves", id: 1)
    food = box("食品ストック箱", pantry, id: 5)

    group = breakdown([
      stock(quantity: 1, location: pantry, box: food, id: 1),
      stock(quantity: BigDecimal("0.5"), location: pantry, id: 2)
    ]).groups.sole

    assert_equal [2], group.stocks.map(&:stock_id)
    assert_equal [[1]], group.boxes.map { |b| b.stocks.map(&:stock_id) }
    assert_equal "1 1/2本", group.subtotal_label
  end

  test "a stock with a box but no location is grouped under the box location" do
    pantry = location("パントリー", id: 1)
    food = box("食品ストック箱", pantry, id: 5)

    group = breakdown([stock(box: food)]).groups.sole

    assert_equal "パントリー", group.name
    assert_equal ["食品ストック箱"], group.boxes.map(&:name)
  end

  test "multiple locations each keep their own boxes and subtotals" do
    closet = location("押し入れ", id: 1)
    pantry = location("パントリー", id: 2)
    groups = breakdown([
      stock(quantity: 12, location: closet, box: box("防災ボックス", closet, id: 1)),
      stock(quantity: 3, location: pantry, box: box("食品ストック箱", pantry, id: 2)),
      stock(quantity: 1, location: pantry)
    ]).groups

    assert_equal [["食品ストック箱"], ["防災ボックス"]], groups.map { |g| g.boxes.map(&:name) }
    assert_equal %w[4本 12本], groups.map(&:subtotal_label)
  end

  test "entries are ordered by expiry with undated last, then by id" do
    fridge = location("冷蔵庫", id: 1)
    group = breakdown([
      stock(location: fridge, id: 4),
      stock(location: fridge, expires_on: TODAY + 7, id: 3),
      stock(location: fridge, expires_on: TODAY + 2, id: 2),
      stock(location: fridge, expires_on: TODAY + 2, id: 1)
    ]).groups.sole

    assert_equal [1, 2, 3, 4], group.stocks.map(&:stock_id)
    assert_nil group.stocks.last.expiry_badge
  end

  test "box entries follow the same expiry order" do
    closet = location("押し入れ", id: 1)
    b = box("防災ボックス", closet, id: 9)
    entries = breakdown([
      stock(location: closet, box: b, id: 1),
      stock(location: closet, box: b, expires_on: TODAY - 1, id: 2)
    ]).groups.sole.boxes.sole.stocks

    assert_equal [2, 1], entries.map(&:stock_id)
    assert_equal "期限切れ", entries.first.expiry_badge.text
  end

  test "quantities without unit are plain numbers" do
    group = breakdown([stock(quantity: 3, location: location("押し入れ", id: 1))], unit: nil).groups.sole

    assert_equal "3", group.subtotal_label
    assert_equal "3", group.stocks.sole.quantity_label
  end

  test "unsaved locations and boxes still get distinct keys" do
    a = location("A")
    b = location("B")
    groups = breakdown([stock(location: a, box: box("x", a)), stock(location: b, box: box("x", b))]).groups

    keys = groups.map(&:key) + groups.flat_map { |g| g.boxes.map(&:key) }
    assert_equal keys.uniq, keys
  end

  # --- 行の操作用の値（TICKET-010） ---

  test "entries carry item name, place name and emptiness for row actions" do
    closet = location("押し入れ", id: 1)
    b = box("防災ボックス", closet, id: 9)
    entries = ItemBreakdown.new([stock(quantity: 0, location: closet, box: b, id: 1), stock(quantity: 2, location: closet, id: 2)],
                                unit: "本", today: TODAY, item_name: "保存水").groups.sole
    boxed = entries.boxes.sole.stocks.sole
    loose = entries.stocks.sole

    assert_equal "保存水", boxed.item_name
    assert_equal "押し入れ / 防災ボックス", boxed.place_name
    assert_predicate boxed, :empty?
    assert_equal "押し入れ", loose.place_name
    assert_not_predicate loose, :empty?
  end

  test "item name defaults to nil" do
    assert_nil breakdown([stock(location: location("x", id: 1))]).groups.sole.stocks.sole.item_name
  end
end
