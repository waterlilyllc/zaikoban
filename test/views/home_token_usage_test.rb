require "test_helper"

# ホーム画面の view にデザイントークン以外の配色・アイコン直書きが
# 再混入しないことを静的に検証する（TICKET-002）。
class HomeTokenUsageTest < ActiveSupport::TestCase
  COLOR_UTILITIES = "(?:text|bg|border|ring|fill|stroke|from|via|to|divide|outline|placeholder|decoration|shadow|accent|caret)"

  FORBIDDEN_PATTERNS = {
    "Tailwind 既定のグレー系パレット" => /\b#{COLOR_UTILITIES}-(?:slate|gray|zinc|neutral|stone)-\d{2,3}\b/,
    "white / black の色クラス" => /\b#{COLOR_UTILITIES}-(?:white|black)\b/,
    "任意値による色指定" => /-\[#/,
    "icon ヘルパを経由しない Material Symbols 要素" => /material-symbols-outlined/,
    "インラインの font-variation-settings" => /font-variation-settings/
  }.freeze

  HOME_VIEW_FILES = Dir[Rails.root.join("app/views/home/**/*.erb")].sort.freeze

  test "home views exist" do
    assert_operator HOME_VIEW_FILES.size, :>=, 5
  end

  FORBIDDEN_PATTERNS.each do |label, pattern|
    test "home views do not contain #{label}" do
      offenders = HOME_VIEW_FILES.flat_map do |path|
        File.readlines(path).each_with_index.filter_map do |line, index|
          "#{Pathname(path).relative_path_from(Rails.root)}:#{index + 1}: #{line.strip}" if line.match?(pattern)
        end
      end

      assert_empty offenders, "#{label} が見つかりました:\n#{offenders.join("\n")}"
    end
  end
end
