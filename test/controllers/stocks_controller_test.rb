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
end
