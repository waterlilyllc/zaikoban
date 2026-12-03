# 画面の view にデザイントークン以外の配色・フォント・アイコン直書きが
# 混入しないことを静的に検証するための共通定義（TICKET-002 / TICKET-005）。
#
# 使い方:
#   class FooTokenUsageTest < ActiveSupport::TestCase
#     extend ViewTokenUsage
#     define_token_usage_tests("foo", Dir[Rails.root.join("app/views/foo/**/*.erb")].sort, min_files: 3)
#   end
module ViewTokenUsage
  COLOR_UTILITIES = "(?:text|bg|border|ring|fill|stroke|from|via|to|divide|outline|placeholder|decoration|shadow|accent|caret)"

  FORBIDDEN_PATTERNS = {
    "Tailwind 既定のグレー系パレット" => /\b#{COLOR_UTILITIES}-(?:slate|gray|zinc|neutral|stone)-\d{2,3}\b/,
    "white / black の色クラス" => /\b#{COLOR_UTILITIES}-(?:white|black)\b/,
    "任意値による色指定" => /-\[#/,
    "任意値によるフォント指定" => /\bfont-\[/,
    "icon ヘルパを経由しない Material Symbols 要素" => /material-symbols-outlined/,
    "インラインの font-variation-settings" => /font-variation-settings/
  }.freeze

  def define_token_usage_tests(screen, files, min_files:)
    test "#{screen} views exist" do
      assert_operator files.size, :>=, min_files
    end

    FORBIDDEN_PATTERNS.each do |label, pattern|
      test "#{screen} views do not contain #{label}" do
        offenders = files.flat_map do |path|
          File.readlines(path).each_with_index.filter_map do |line, index|
            "#{Pathname(path).relative_path_from(Rails.root)}:#{index + 1}: #{line.strip}" if line.match?(pattern)
          end
        end

        assert_empty offenders, "#{label} が見つかりました:\n#{offenders.join("\n")}"
      end
    end
  end
end
