require "test_helper"
require_relative "../support/view_token_usage"

# 備蓄一覧の view にデザイントークン以外の配色・フォント・アイコン直書きが
# 混入しないことを静的に検証する（TICKET-005）。
class StocksTokenUsageTest < ActiveSupport::TestCase
  extend ViewTokenUsage

  define_token_usage_tests "stocks", Dir[Rails.root.join("app/views/stocks/**/*.erb")].sort.freeze, min_files: 8
end
