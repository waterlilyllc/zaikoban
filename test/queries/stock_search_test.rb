require "test_helper"

class StockSearchTest < ActiveSupport::TestCase
  fixtures :all

  # --- 2.1 正規化 ---

  test "query strips surrounding half- and full-width spaces" do
    assert_equal "牛乳", StockSearch.new("　 牛乳 　").query
  end

  test "keeps inner spaces" do
    assert_equal "保存水 2L", StockSearch.new(" 保存水 2L ").query
  end

  [nil, "", "   ", "　　", ["牛乳"], { "a" => "牛乳" }, 123].each do |raw|
    test "query #{raw.inspect} is treated as no search" do
      search = StockSearch.new(raw)
      assert_nil search.query
      assert_not search.active?
    end
  end

  test "query is truncated to MAX_QUERY_LENGTH characters" do
    search = StockSearch.new("あ" * 150)
    assert_equal 100, StockSearch::MAX_QUERY_LENGTH
    assert_equal "あ" * 100, search.query
  end

  test "active? is true for a present query" do
    assert_predicate StockSearch.new("牛乳"), :active?
  end

  # --- 2.2 絞り込み ---

  def names(relation)
    relation.map { |stock| stock.item.name }
  end

  test "without a query the relation is returned unchanged" do
    relation = Stock.by_expiry
    assert_same relation, StockSearch.new(" ").call(relation)
  end

  test "filters stocks by partial item name" do
    result = StockSearch.new("乳").call(Stock.all)
    assert_equal %w[牛乳 牛乳], names(result)
  end

  test "matching ignores ASCII letter case" do
    item = Item.create!(name: "Coffee Beans", unit: "袋")
    stock = Stock.create!(item:, quantity: 1)

    assert_equal [stock], StockSearch.new("coffee").call(Stock.all).to_a
    assert_equal [stock], StockSearch.new("BEANS").call(Stock.all).to_a
  end

  test "LIKE wildcards in the query are matched literally" do
    percent = Stock.create!(item: Item.create!(name: "100%ジュース"), quantity: 1)
    underscore = Stock.create!(item: Item.create!(name: "A_B"), quantity: 1)
    backslash = Stock.create!(item: Item.create!(name: 'C\\D'), quantity: 1)

    assert_equal [percent], StockSearch.new("%").call(Stock.all).to_a
    assert_equal [underscore], StockSearch.new("_").call(Stock.all).to_a
    assert_equal [backslash], StockSearch.new("\\").call(Stock.all).to_a
  end

  test "keeps the order of the given relation" do
    result = StockSearch.new("牛乳").call(Stock.by_expiry)
    assert_equal [stocks(:milk_fridge_opened), stocks(:milk_fridge_new)], result.to_a
  end

  test "keeps includes of the given relation" do
    result = StockSearch.new("牛乳").call(Stock.includes(:item, :location, box: :location))
    assert result.to_a.all? { |stock| stock.association(:location).loaded? }
  end

  test "defaults to all stocks" do
    assert_equal Stock.count, StockSearch.new(nil).call.count
    assert_equal 1, StockSearch.new("ティッシュ").call.count
  end

  test "returns nothing when no item matches" do
    assert_empty StockSearch.new("存在しない品").call(Stock.all)
  end
end
