require "test_helper"
require_relative "../support/view_token_usage"

# 共通部品（shared）の view にデザイントークン以外の配色・アイコン直書きが
# 混入しないことを静的に検証する（TICKET-020 トースト、TICKET-019 状態バッジ）。
class SharedTokenUsageTest < ActiveSupport::TestCase
  extend ViewTokenUsage

  define_token_usage_tests "shared", Dir[Rails.root.join("app/views/shared/**/*.erb")].sort.freeze, min_files: 3
end
