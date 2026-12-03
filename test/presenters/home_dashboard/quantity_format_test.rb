require "test_helper"

class HomeDashboard::QuantityFormatTest < ActiveSupport::TestCase
  test "drops the fractional part of whole numbers" do
    assert_equal "2ロール", HomeDashboard::QuantityFormat.call(2, "ロール")
    assert_equal "2ロール", HomeDashboard::QuantityFormat.call(BigDecimal("2.00"), "ロール")
    assert_equal "6本", HomeDashboard::QuantityFormat.call(6.0, "本")
  end

  test "keeps meaningful fractions without trailing zeros" do
    assert_equal "1.5kg", HomeDashboard::QuantityFormat.call(BigDecimal("1.50"), "kg")
    assert_equal "0.25L", HomeDashboard::QuantityFormat.call(0.25, "L")
  end

  test "renders only the number when unit is blank" do
    assert_equal "3", HomeDashboard::QuantityFormat.call(3, nil)
    assert_equal "3", HomeDashboard::QuantityFormat.call(3, "")
  end
end
