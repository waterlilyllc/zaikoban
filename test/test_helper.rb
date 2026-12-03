ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    parallelize(workers: :number_of_processors)

    # すべてのテストで test/fixtures/*.yml を読み込む（空のテーブルを前提にするテストは明示的に消す）
    fixtures :all
  end
end
