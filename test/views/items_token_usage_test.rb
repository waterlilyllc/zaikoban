require "test_helper"
require_relative "../support/view_token_usage"

# アイテム詳細の view にデザイントークン以外の配色・フォント・アイコン直書きが
# 混入しないことを静的に検証する（TICKET-008）。
class ItemsTokenUsageTest < ActiveSupport::TestCase
  extend ViewTokenUsage

  define_token_usage_tests "items", Dir[Rails.root.join("app/views/items/**/*.erb")].sort.freeze, min_files: 5
end
