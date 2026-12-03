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

  test "url is the detail placeholder until the detail screen exists" do
    assert_equal "#", present.url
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

  # --- 1.3 remaining_label ---

  {
    3 => "3",
    "3.00" => "3",
    0 => "0",
    "0.25" => "1/4",
    "0.33" => "1/3",
    "0.5" => "1/2",
    "0.67" => "2/3",
    "0.75" => "3/4",
    "1.5" => "1 1/2",
    "2.25" => "2 1/4",
    "1.2" => "1.2",
    "0.34" => "0.34",
    "10.05" => "10.05"
  }.each do |quantity, expected|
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

  # --- 1.4 expiry_label / expiry_tone ---

  test "expiry label and tone are nil without an expiry date" do
    presenter = present(build_stock(expires_on: nil))
    assert_nil presenter.expiry_label
    assert_nil presenter.expiry_tone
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
      presenter = present(build_stock(expires_on: TODAY + offset))
      assert_equal label, presenter.expiry_label
      assert_equal tone, presenter.expiry_tone
    end
  end

  test "expiry is computed against the injected today" do
    stock = build_stock(expires_on: Date.new(2026, 12, 10))
    assert_equal "残り7日", present(stock, today: Date.new(2026, 12, 3)).expiry_label
    assert_equal "今日まで", present(stock, today: Date.new(2026, 12, 10)).expiry_label
    assert_equal "期限切れ", present(stock, today: Date.new(2026, 12, 11)).expiry_label
  end

  test "today defaults to Date.current" do
    travel_to Time.zone.local(2026, 12, 3, 12) do
      presenter = StockCardPresenter.new(build_stock(expires_on: Date.new(2026, 12, 5)))
      assert_equal "残り2日", presenter.expiry_label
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
      %i[name location_name location_icon image_url remaining_label expiry_label expiry_tone url].each do |m|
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
