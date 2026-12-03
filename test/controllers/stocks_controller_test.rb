require "test_helper"

class StocksControllerTest < ActionDispatch::IntegrationTest
  test "/stocks resolves to stocks#index" do
    assert_routing "/stocks", controller: "stocks", action: "index"
  end

  test "stocks_path helper points to /stocks" do
    assert_equal "/stocks", stocks_path
  end

  test "existing root and health check routes are preserved" do
    assert_routing "/", controller: "home", action: "index"
    assert_routing "/up", controller: "rails/health", action: "show"
  end

  test "only the index action is routed for stocks" do
    stock_actions = Rails.application.routes.routes
      .select { |r| r.defaults[:controller] == "stocks" }
      .map { |r| r.defaults[:action] }
    assert_equal ["index"], stock_actions.uniq
  end

  test "GET /stocks responds with 200 OK as HTML" do
    get stocks_path
    assert_response :success
    assert_equal "text/html", response.media_type
  end

  BLOCK_TEST_IDS = %w[
    stock-list-header
    stock-list-search
    stock-list-categories
    stock-list
    stock-list-fab
    stock-list-bottom-nav
  ].freeze

  test "GET /stocks renders root container with FIX body classes (without md:hidden)" do
    get stocks_path
    assert_select "[data-testid=stock-list-root]" do |roots|
      classes = roots.first["class"].split
      %w[bg-surface text-on-surface font-body antialiased min-h-screen flex flex-col relative pb-28 max-w-md mx-auto].each do |klass|
        assert_includes classes, klass
      end
      assert_not_includes classes, "md:hidden"
    end
  end

  test "GET /stocks renders all blocks in FIX order" do
    get stocks_path
    BLOCK_TEST_IDS.each do |id|
      assert_select "[data-testid=stock-list-root] [data-testid=?]", id, count: 1
    end
    positions = BLOCK_TEST_IDS.map { |id| response.body.index(%(data-testid="#{id}")) }
    assert_equal positions.sort, positions, "blocks must appear in FIX order"
  end

  test "GET /stocks list container is the main landmark" do
    get stocks_path
    assert_select "main[data-testid=stock-list]"
  end

  test "layout is shared and unchanged by this screen" do
    get stocks_path
    assert_select "html[lang=ja]"
    assert_select "script[src*=?]", "cdn.tailwindcss.com"
  end
end
