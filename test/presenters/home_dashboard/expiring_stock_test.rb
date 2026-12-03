require "test_helper"

class HomeDashboard::ExpiringStockTest < ActiveSupport::TestCase
  def build(**overrides)
    HomeDashboard::ExpiringStock.new(
      id: 1,
      name: "牛乳", quantity: 1, unit: "本", location_name: "冷蔵庫",
      expires_on: Date.new(2026, 12, 5), days_left: 2, **overrides
    )
  end

  test "days_left_label shows remaining days" do
    assert_equal "残り2日", build(days_left: 2).days_left_label
    assert_equal "残り12日", build(days_left: 12).days_left_label
  end

  test "days_left_label shows 今日まで on the expiry day" do
    assert_equal "今日まで", build(days_left: 0).days_left_label
  end

  test "days_left_label shows 期限切れ after expiry" do
    assert_equal "期限切れ", build(days_left: -1).days_left_label
  end

  test "urgency threshold is defined on ExpiringStock" do
    assert_equal 3, HomeDashboard::ExpiringStock::URGENT_DAYS
    assert_not HomeDashboard.const_defined?(:URGENT_DAYS, false)
  end

  test "urgent? is true up to 3 days left including expired" do
    assert build(days_left: 3).urgent?
    assert build(days_left: 0).urgent?
    assert build(days_left: -5).urgent?
    assert_not build(days_left: 4).urgent?
  end

  test "location_label falls back to 場所未設定" do
    assert_equal "冷蔵庫", build.location_label
    assert_equal "場所未設定", build(location_name: nil).location_label
    assert_equal "場所未設定", build(location_name: "").location_label
  end

  test "quantity_label combines quantity and unit" do
    assert_equal "1本", build.quantity_label
  end

  test "is immutable and requires all attributes" do
    stock = build
    assert_predicate stock, :frozen?
    assert_not_respond_to stock, :name=
    assert_raises(ArgumentError) { HomeDashboard::ExpiringStock.new(name: "牛乳") }
  end
end
