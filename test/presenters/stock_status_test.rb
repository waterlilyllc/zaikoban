require "test_helper"

class StockStatusTest < ActiveSupport::TestCase
  D = ->(v) { v.nil? ? nil : BigDecimal(v.to_s) }

  # --- 1.1 在庫状態 ---

  [
    # total,  threshold, level
    [0,       nil,       :out],
    [0,       5,         :out],
    ["-1",    nil,       :out],
    [nil,     nil,       :out],
    [nil,     3,         :out],
    ["0.01",  nil,       :enough],
    ["0.01",  1,         :low],
    [1,       1,         :low],
    ["1.01",  1,         :enough],
    [5,       6,         :low],
    [6,       6,         :low],
    [7,       6,         :enough],
    [3,       0,         :enough],
    [12,      nil,       :enough]
  ].each do |total, threshold, expected|
    test "level(total: #{total.inspect}, threshold: #{threshold.inspect}) is #{expected}" do
      assert_equal expected, StockStatus.level(total: D.(total), threshold: D.(threshold))
    end
  end

  test "needs_restock? is true for out and low only" do
    assert StockStatus.needs_restock?(total: 0, threshold: nil)
    assert StockStatus.needs_restock?(total: 1, threshold: 2)
    assert_not StockStatus.needs_restock?(total: 3, threshold: 2)
    assert_not StockStatus.needs_restock?(total: 3, threshold: nil)
  end

  test "needs_restock? agrees with Item#low_stock? for every combination" do
    [nil, 0, 1, 2].each do |threshold|
      [[], [0], [1], [1, 1], ["0.5", "0.5"], [3]].each_with_index do |quantities, i|
        item = Item.create!(name: "判定#{threshold.inspect}-#{i}", low_stock_threshold: threshold)
        quantities.each { |q| item.stocks.create!(quantity: BigDecimal(q.to_s)) }
        item.reload

        assert_equal item.low_stock?,
                     StockStatus.needs_restock?(total: item.total_quantity, threshold: item.low_stock_threshold),
                     "threshold=#{threshold.inspect} quantities=#{quantities.inspect}"
      end
    end
  end

  # --- 1.2 バッジ ---

  test "expiry_badge is nil without an expiry date" do
    assert_nil StockStatus.expiry_badge(nil)
  end

  {
    -1 => [:danger, "期限切れ"],
    0 => [:danger, "今日まで"],
    3 => [:danger, "残り3日"],
    4 => [:warning, "残り4日"],
    7 => [:warning, "残り7日"],
    8 => [:normal, "残り8日"]
  }.each do |days, (tone, text)|
    test "expiry_badge(#{days}) is #{tone} with text #{text}" do
      badge = StockStatus.expiry_badge(days)
      assert_equal :expiry, badge.kind
      assert_equal tone, badge.tone
      assert_equal text, badge.text
      assert_equal StockStatus::STYLES.fetch(tone)[:classes], badge.classes
      assert_equal StockStatus::STYLES.fetch(tone)[:icon], badge.icon
    end
  end

  {
    [0, nil] => [:out, "在庫なし"],
    [1, 2] => [:low, "残りわずか"],
    [5, 2] => [:enough, "十分"]
  }.each do |(total, threshold), (tone, text)|
    test "level_badge(total: #{total}, threshold: #{threshold.inspect}) is #{tone}" do
      badge = StockStatus.level_badge(total:, threshold:)
      assert_equal :level, badge.kind
      assert_equal tone, badge.tone
      assert_equal text, badge.text
    end
  end

  test "every tone has token classes and an icon" do
    assert_equal %i[danger warning normal out low enough].sort, StockStatus::STYLES.keys.sort
    StockStatus::STYLES.each_value do |style|
      assert_match(/\Abg-[a-z-]+ text-[a-z-]+\z/, style[:classes])
      assert_predicate style[:icon], :present?
    end
  end

  test "danger tone matches the urgent wording used on home" do
    assert_equal "bg-error-container text-on-error-container", StockStatus::STYLES[:danger][:classes]
  end

  test "style raises for an unknown tone" do
    assert_raises(KeyError) { StockStatus.style(:unknown) }
  end

  test "badges are immutable" do
    assert_predicate StockStatus.expiry_badge(1), :frozen?
  end
end
