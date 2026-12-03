require "test_helper"

class ExpiryLabelTest < ActiveSupport::TestCase
  {
    -30 => ["期限切れ", :danger, true],
    -1 => ["期限切れ", :danger, true],
    0 => ["今日まで", :danger, true],
    1 => ["残り1日", :danger, true],
    3 => ["残り3日", :danger, true],
    4 => ["残り4日", :warning, false],
    7 => ["残り7日", :warning, false],
    8 => ["残り8日", :normal, false],
    365 => ["残り365日", :normal, false]
  }.each do |days_left, (text, tone, urgent)|
    test "#{days_left} days left: #{text} / #{tone} / urgent=#{urgent}" do
      assert_equal text, ExpiryLabel.text(days_left)
      assert_equal tone, ExpiryLabel.tone(days_left)
      assert_equal urgent, ExpiryLabel.urgent?(days_left)
    end
  end

  test "nil days_left (no expiry) yields nil text and tone and is not urgent" do
    assert_nil ExpiryLabel.text(nil)
    assert_nil ExpiryLabel.tone(nil)
    assert_not ExpiryLabel.urgent?(nil)
  end

  test "days_until computes whole days from today and is nil without a date" do
    today = Date.new(2026, 12, 3)
    assert_equal 2, ExpiryLabel.days_until(Date.new(2026, 12, 5), today:)
    assert_equal(-1, ExpiryLabel.days_until(Date.new(2026, 12, 2), today:))
    assert_nil ExpiryLabel.days_until(nil, today:)
  end

  test "thresholds" do
    assert_equal 3, ExpiryLabel::URGENT_DAYS
    assert_equal 7, ExpiryLabel::WARNING_DAYS
  end
end
