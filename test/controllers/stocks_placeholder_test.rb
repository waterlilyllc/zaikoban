require "test_helper"

# TICKET-004: 詳細（TICKET-008）・追加フォーム（TICKET-011）が実装されるまでのプレースホルダ
class StocksPlaceholderTest < ActionDispatch::IntegrationTest
  {
    "show" => { path: "/stocks/1", title: "備蓄詳細 - 在庫番", heading: "備蓄詳細", testid: "stock-detail-placeholder" },
    "new" => { path: "/stocks/new", title: "備蓄を追加 - 在庫番", heading: "備蓄を追加", testid: "stock-new-placeholder" }
  }.each do |action, spec|
    test "GET #{spec[:path]} renders the #{action} placeholder" do
      get spec[:path]

      assert_response :success
      assert_select "title", spec[:title]
      assert_select "[data-testid=?]", spec[:testid] do
        assert_select "h1", spec[:heading]
        assert_select "p", text: "この画面は準備中です"
        assert_select "a[href=?][aria-label=?]", "/stocks", "備蓄一覧へ戻る"
        assert_select "a[href=?]", "/stocks", text: "備蓄一覧へ戻る"
      end
    end

    test "GET #{spec[:path]} issues no database queries" do
      queries = []
      callback = ->(*, payload) { queries << payload[:sql] unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }

      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { get spec[:path] }

      assert_response :success
      assert_empty queries
    end
  end

  test "placeholder links show a keyboard focus ring" do
    get "/stocks/new"

    links = css_select("[data-testid=stock-new-placeholder] a")
    assert_equal 2, links.size
    links.each { |a| assert_includes a["class"].split, "focus-visible:outline-primary" }
  end

  test "detail placeholder accepts any id and does not echo it" do
    get "/stocks/%3Cscript%3E"

    assert_response :success
    assert_not_includes response.body, "<script>"
  end
end
