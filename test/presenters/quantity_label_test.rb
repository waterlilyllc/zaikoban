require "test_helper"

class QuantityLabelTest < ActiveSupport::TestCase
  # --- 既定（小数表記）: ホーム画面の表記 ---

  test "drops the fractional part of whole numbers" do
    assert_equal "2ロール", QuantityLabel.call(2, "ロール")
    assert_equal "2ロール", QuantityLabel.call(BigDecimal("2.00"), "ロール")
    assert_equal "6本", QuantityLabel.call(6.0, "本")
    assert_equal "0", QuantityLabel.call(0, nil)
  end

  test "keeps meaningful decimals without trailing zeros by default" do
    assert_equal "1.5kg", QuantityLabel.call(BigDecimal("1.50"), "kg")
    assert_equal "0.25L", QuantityLabel.call(0.25, "L")
  end

  test "renders only the number when unit is blank" do
    assert_equal "3", QuantityLabel.call(3, nil)
    assert_equal "3", QuantityLabel.call(3, "")
  end

  test "treats nil quantity as zero" do
    assert_equal "0個", QuantityLabel.call(nil, "個")
  end

  # --- fractions: true（分数表記）: 備蓄カードの表記 ---

  {
    "3" => "3",
    "3.00" => "3",
    "0" => "0",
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
    test "fractions: true formats #{quantity} as #{expected}" do
      assert_equal expected, QuantityLabel.call(BigDecimal(quantity), nil, fractions: true)
    end
  end

  test "fractions: true appends the unit" do
    assert_equal "1/2本", QuantityLabel.call(BigDecimal("0.5"), "本", fractions: true)
    assert_equal "12ロール", QuantityLabel.call(12, "ロール", fractions: true)
  end

  test "fractions: true also accepts floats" do
    assert_equal "1/4", QuantityLabel.call(0.25, nil, fractions: true)
  end
end
