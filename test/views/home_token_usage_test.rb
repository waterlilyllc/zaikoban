require "test_helper"
require_relative "../support/view_token_usage"

# ホーム画面の view にデザイントークン以外の配色・アイコン直書きが
# 再混入しないことを静的に検証する（TICKET-002）。
class HomeTokenUsageTest < ActiveSupport::TestCase
  extend ViewTokenUsage

  define_token_usage_tests "home", Dir[Rails.root.join("app/views/home/**/*.erb")].sort.freeze, min_files: 5
end
