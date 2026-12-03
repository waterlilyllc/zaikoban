require "test_helper"

class DummyStocksTest < ActiveSupport::TestCase
  TODAY = Date.new(2026, 12, 3)

  def cards
    DummyStocks.build(today: TODAY).map { |stock| StockCardPresenter.new(stock, today: TODAY) }
  end

  test "builds several unsaved stocks with items" do
    stocks = DummyStocks.build(today: TODAY)
    assert_operator stocks.size, :>=, 5
    assert stocks.all? { |s| s.is_a?(Stock) && s.new_record? && s.item.is_a?(Item) }
  end

  test "covers every expiry pattern" do
    labels = cards.map(&:expiry_label)
    assert_includes labels, "期限切れ"
    assert_includes labels, "今日まで"
    assert_includes labels, nil
    assert(labels.compact.any? { |l| l.match?(/\A残り\d+日\z/) })
    assert_equal %i[danger normal warning], cards.filter_map(&:expiry_tone).uniq.sort
  end

  test "covers quantity patterns: fraction, mixed number, unit and zero" do
    labels = cards.map(&:remaining_label)
    assert_includes labels, "1/4"
    assert(labels.any? { |l| l.match?(%r{\A\d+ \d/\d}) }, "mixed number expected: #{labels}")
    assert(labels.any? { |l| l.match?(/\A\d+[^\d\s\/.]+\z/) }, "unit expected: #{labels}")
    assert(labels.any? { |l| l.start_with?("0") && !l.include?("/") }, "zero expected: #{labels}")
  end

  test "covers location patterns: location only, location with box, and none" do
    names = cards.map(&:location_name)
    assert_includes names, "冷蔵庫"
    assert(names.any? { |n| n.include?(" / ") })
    assert_includes names, "場所未設定"
  end

  test "expiry dates are relative to the given today" do
    later = Date.new(2027, 6, 1)
    labels = DummyStocks.build(today: later).map { |s| StockCardPresenter.new(s, today: later).expiry_label }
    assert_equal cards.map(&:expiry_label), labels
  end

  test "building dummy stocks neither reads nor writes records" do
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] unless payload[:name] == "SCHEMA" || payload[:cached] }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { cards }
    assert_empty queries
  end
end
