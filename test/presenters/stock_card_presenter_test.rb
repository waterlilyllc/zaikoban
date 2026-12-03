require "test_helper"

class StockCardPresenterTest < ActiveSupport::TestCase
  TODAY = Date.new(2026, 12, 3)

  def build_stock(name: "牛乳", unit: nil, quantity: 1, expires_on: nil, location: nil, box: nil)
    Stock.new(item: Item.new(name:, unit:), quantity:, expires_on:, location:, box:)
  end

  def present(stock = build_stock, today: TODAY)
    StockCardPresenter.new(stock, today:)
  end

  # --- 1.1 name / url / image_url ---

  test "name is the item name" do
    assert_equal "牛乳", present(build_stock(name: "牛乳")).name
  end

  test "url is the placeholder when the item is not persisted" do
    assert_equal "#", present.url
  end

  test "url points to the item detail when the item is persisted (TICKET-008)" do
    item = Item.create!(name: "詳細リンク確認用")

    assert_equal "/items/#{item.id}", present(Stock.new(item:, quantity: 1)).url
  end

  test "image_url is nil because stocks have no image yet" do
    assert_nil present.image_url
  end

  # --- 1.2 location ---

  test "location_name is the location name when only a location is set" do
    stock = build_stock(location: Location.new(name: "冷蔵庫"))
    assert_equal "冷蔵庫", present(stock).location_name
  end

  test "location_name joins location and box names" do
    fridge = Location.new(name: "納戸")
    stock = build_stock(location: fridge, box: Box.new(name: "防災ボックス", location: fridge))
    assert_equal "納戸 / 防災ボックス", present(stock).location_name
  end

  test "location_name falls back to the box's location when the stock has no location" do
    storage = Location.new(name: "納戸")
    stock = build_stock(box: Box.new(name: "防災ボックス", location: storage))
    assert_equal "納戸 / 防災ボックス", present(stock).location_name
  end

  test "location_name says 場所未設定 when neither location nor box is set" do
    assert_equal "場所未設定", present(build_stock).location_name
  end

  test "location_icon uses the location icon when present" do
    stock = build_stock(location: Location.new(name: "冷蔵庫", icon: "kitchen"))
    assert_equal "kitchen", present(stock).location_icon
  end

  test "location_icon falls back to the default when icon is blank or location is missing" do
    assert_equal "location_on", present(build_stock(location: Location.new(name: "棚", icon: ""))).location_icon
    assert_equal "location_on", present(build_stock).location_icon
  end

  # --- 1.3 remaining_label（規則の網羅は QuantityLabelTest。ここでは分数表記での委譲を確認） ---

  { 3 => "3", "0.25" => "1/4", "1.5" => "1 1/2", "1.2" => "1.2" }.each do |quantity, expected|
    test "remaining_label formats #{quantity.inspect} as #{expected}" do
      assert_equal expected, present(build_stock(quantity: BigDecimal(quantity.to_s))).remaining_label
    end
  end

  test "remaining_label appends the item unit" do
    assert_equal "12ロール", present(build_stock(quantity: 12, unit: "ロール")).remaining_label
    assert_equal "1/2本", present(build_stock(quantity: BigDecimal("0.5"), unit: "本")).remaining_label
    assert_equal "0個", present(build_stock(quantity: 0, unit: "個")).remaining_label
  end

  test "remaining_label ignores a blank unit" do
    assert_equal "3", present(build_stock(quantity: 3, unit: "")).remaining_label
  end

  test "remaining_label treats nil quantity as zero" do
    assert_equal "0", present(build_stock(quantity: nil)).remaining_label
  end

  # --- 1.4 期限（expiry_badge。TICKET-019 で expiry_label / expiry_tone を置き換え） ---

  test "expiry badge is nil without an expiry date" do
    assert_nil present(build_stock(expires_on: nil)).expiry_badge
  end

  test "legacy expiry_label / expiry_tone are removed in favour of expiry_badge" do
    %i[expiry_label expiry_tone].each { |m| assert_not_respond_to present, m }
  end

  {
    -30 => ["期限切れ", :danger],
    -1 => ["期限切れ", :danger],
    0 => ["今日まで", :danger],
    1 => ["残り1日", :danger],
    3 => ["残り3日", :danger],
    4 => ["残り4日", :warning],
    7 => ["残り7日", :warning],
    8 => ["残り8日", :normal],
    365 => ["残り365日", :normal]
  }.each do |offset, (label, tone)|
    test "expiry #{offset} days from today is labelled #{label} with #{tone} tone" do
      badge = present(build_stock(expires_on: TODAY + offset)).expiry_badge
      assert_equal label, badge.text
      assert_equal tone, badge.tone
    end
  end

  test "expiry is computed against the injected today" do
    stock = build_stock(expires_on: Date.new(2026, 12, 10))
    assert_equal "残り7日", present(stock, today: Date.new(2026, 12, 3)).expiry_badge.text
    assert_equal "今日まで", present(stock, today: Date.new(2026, 12, 10)).expiry_badge.text
    assert_equal "期限切れ", present(stock, today: Date.new(2026, 12, 11)).expiry_badge.text
  end

  test "today defaults to Date.current" do
    travel_to Time.zone.local(2026, 12, 3, 12) do
      presenter = StockCardPresenter.new(build_stock(expires_on: Date.new(2026, 12, 5)))
      assert_equal "残り2日", presenter.expiry_badge.text
    end
  end

  # --- 1.5 no database access ---

  test "presenting a stock issues no database queries" do
    storage = Location.new(name: "納戸", icon: "inventory_2")
    stock = build_stock(unit: "本", quantity: BigDecimal("1.5"), expires_on: TODAY + 2,
                        box: Box.new(name: "防災ボックス", location: storage))

    queries = []
    callback = ->(*, payload) { queries << payload[:sql] unless payload[:name] == "SCHEMA" || payload[:cached] }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      presenter = present(stock)
      %i[name location_name location_icon image_url remaining_label expiry_badge url].each do |m|
        presenter.public_send(m)
      end
    end
    assert_empty queries
  end

  test "location_icon follows the box's location when the stock has no location" do
    storage = Location.new(name: "納戸", icon: "inventory_2")
    stock = build_stock(box: Box.new(name: "箱", location: storage))
    assert_equal "inventory_2", present(stock).location_icon
  end
end

class StockCardPresenterStatusTest < ActiveSupport::TestCase
  TODAY = Date.new(2026, 12, 3)

  def build_stock(quantity: 1, threshold: nil, expires_on: nil)
    Stock.new(item: Item.new(name: "牛乳", low_stock_threshold: threshold), quantity:, expires_on:)
  end

  # --- TICKET-019 4.1 ---

  test "expiry_badge follows the shared expiry status" do
    badge = StockCardPresenter.new(build_stock(expires_on: TODAY + 2), today: TODAY).expiry_badge
    assert_equal StockStatus.expiry_badge(2), badge
  end

  test "expiry_badge is nil without an expiry date" do
    assert_nil StockCardPresenter.new(build_stock, today: TODAY).expiry_badge
  end

  test "level is judged by the given item total, not by the stock's own quantity" do
    stock = build_stock(quantity: 1, threshold: 2)
    presenter = StockCardPresenter.new(stock, today: TODAY, item_total: 5)
    assert_equal :enough, presenter.level_badge.tone
    assert_not presenter.show_level_badge?
  end

  {
    [0, nil] => [:out, true],
    [2, 2] => [:low, true],
    [3, 2] => [:enough, false]
  }.each do |(total, threshold), (tone, shown)|
    test "item total #{total} with threshold #{threshold.inspect} is #{tone}" do
      presenter = StockCardPresenter.new(build_stock(threshold:), today: TODAY, item_total: BigDecimal(total.to_s))
      assert_equal tone, presenter.level_badge.tone
      assert_equal shown, presenter.show_level_badge?
    end
  end

  test "item_total falls back to the item's total quantity" do
    item = Item.create!(name: "合計フォールバック品", low_stock_threshold: 2)
    item.stocks.create!(quantity: 1)
    item.stocks.create!(quantity: 2)
    presenter = StockCardPresenter.new(item.stocks.first, today: TODAY)
    assert_equal :enough, presenter.level_badge.tone
  end

  # --- 使った（TICKET-010） ---

  test "use_path is the consumption path for a persisted stock" do
    stock = stocks(:milk_fridge_new)

    assert_equal "/stocks/#{stock.id}/consumption", StockCardPresenter.new(stock).use_path
  end

  test "use_path is nil for an unsaved stock" do
    assert_nil StockCardPresenter.new(Stock.new(item: Item.new(name: "未保存"), quantity: 1)).use_path
  end
end
