require "test_helper"

class LocationLabelTest < ActiveSupport::TestCase
  test "UNSET is the shared wording for a missing location" do
    assert_equal "場所未設定", LocationLabel::UNSET
    assert_predicate LocationLabel::UNSET, :frozen?
  end

  test "home dashboard and stock card share the same wording" do
    assert_same LocationLabel::UNSET, HomeDashboard::UNSET_LOCATION_LABEL
    assert_same LocationLabel::UNSET, StockCardPresenter::NO_LOCATION_LABEL
  end

  # --- 「場所 / 箱」の連結規則（TICKET-008 で StockCardPresenter と内訳行から共通化） ---

  def stock(location: nil, box: nil)
    Stock.new(item: Item.new(name: "x"), quantity: 1, location:, box:)
  end

  test "name joins location and box" do
    location = Location.new(name: "納戸")
    box = Box.new(name: "防災ボックス", location:)

    assert_equal "納戸 / 防災ボックス", LocationLabel.name(stock(location:, box:))
    assert_equal "納戸", LocationLabel.name(stock(location:))
  end

  test "name falls back to the box location and then to UNSET" do
    box = Box.new(name: "食品箱", location: Location.new(name: "パントリー"))

    assert_equal "パントリー / 食品箱", LocationLabel.name(stock(box:))
    assert_equal "場所未設定", LocationLabel.name(stock)
  end

  test "icon is the location icon or the default" do
    assert_equal "kitchen", LocationLabel.icon(stock(location: Location.new(name: "冷蔵庫", icon: "kitchen")))
    assert_equal "shelves", LocationLabel.icon(stock(box: Box.new(name: "b", location: Location.new(name: "p", icon: "shelves"))))
    assert_equal "location_on", LocationLabel.icon(stock(location: Location.new(name: "押し入れ")))
    assert_equal "location_on", LocationLabel.icon(stock)
  end

  test "location_of is public and falls back to the box location (TICKET-009)" do
    pantry = Location.new(name: "パントリー")

    assert_same pantry, LocationLabel.location_of(stock(box: Box.new(name: "b", location: pantry)))
    assert_nil LocationLabel.location_of(stock)
  end
end
