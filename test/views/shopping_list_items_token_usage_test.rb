require "test_helper"
require_relative "../support/view_token_usage"

# 買い物リスト画面の view にデザイントークン以外の配色・アイコン直書きが
# 混入しないことを静的に検証する（TICKET-015）。
class ShoppingListItemsTokenUsageTest < ActiveSupport::TestCase
  extend ViewTokenUsage

  define_token_usage_tests "shopping_list_items",
                           Dir[Rails.root.join("app/views/shopping_list_items/**/*.erb")].sort.freeze,
                           min_files: 5
end
