require "test_helper"

# アプリのタイムゾーンは日本時間（Asia/Tokyo）。DB 保存は UTC のまま。
class TimeZoneTest < ActiveSupport::TestCase
  test "アプリのタイムゾーンは Asia/Tokyo" do
    assert_equal "Tokyo", Rails.application.config.time_zone
    assert_equal "Asia/Tokyo", Time.zone.tzinfo.identifier
  end

  test "Date.current は日本時間の日付になる（UTC 23:30 は翌日）" do
    travel_to Time.utc(2026, 12, 3, 23, 30) do
      assert_equal Date.new(2026, 12, 4), Date.current
      assert_equal 8, Time.current.hour
    end
  end

  test "DB への保存は UTC のまま" do
    assert_equal :utc, ActiveRecord.default_timezone
  end
end
