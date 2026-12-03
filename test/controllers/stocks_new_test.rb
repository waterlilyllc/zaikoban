require "test_helper"

# TICKET-011: 追加フォーム（GET /stocks/new）と登録（POST /stocks）
class StocksNewTest < ActionDispatch::IntegrationTest
  fixtures :all

  def valid_params(**overrides)
    { stock: { name: "サバ缶", quantity: "3", unit: "缶", expires_on: "2027-06-30",
               location_name: "パントリー", box_name: "食品ストック箱" }.merge(overrides) }
  end

  # --- ルート ---

  test "POST /stocks routes to stocks#create" do
    assert_routing({ method: "post", path: "/stocks" }, controller: "stocks", action: "create")
  end

  # --- 3.1 表示 ---

  test "GET /stocks/new renders the add form with title, heading and back link" do
    get new_stock_path

    assert_response :success
    assert_select "title", "備蓄を追加 - 在庫番"
    assert_select "[data-testid=stock-new]" do
      assert_select "h1", "備蓄を追加"
      assert_select "a[href=?][aria-label=?]", "/stocks", "備蓄一覧へ戻る" do |a|
        assert_includes a.first["class"].split, "focus-visible:outline-primary"
        assert_select "span.material-symbols-outlined[aria-hidden=true]", "arrow_back"
      end
    end
    assert_select "[data-testid=stock-new-placeholder]", 0
  end

  test "form posts to /stocks with a CSRF token" do
    ActionController::Base.allow_forgery_protection = true
    get new_stock_path
    assert_select "form[data-testid=stock-form][action=?][method=post]", "/stocks" do
      assert_select "input[type=hidden][name=authenticity_token]", 1
      assert_select "button[type=submit]", text: /登録する/
    end
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  {
    "stock_name" => "名前",
    "stock_quantity" => "量",
    "stock_unit" => "単位",
    "stock_expires_on" => "期限",
    "stock_location_name" => "場所",
    "stock_box_name" => "箱"
  }.each do |id, label|
    test "field #{id} has a label #{label}" do
      get new_stock_path
      assert_select "label[for=?]", id, text: /#{label}/
      assert_select "##{id}", 1
    end
  end

  test "inputs are mobile friendly" do
    get new_stock_path
    assert_select "input#stock_name[type=text][required][maxlength=?]", "100"
    assert_select "input#stock_quantity[type=text][inputmode=decimal][required]"
    assert_select "input#stock_unit[type=text][maxlength=?]", "10"
    assert_select "input#stock_expires_on[type=date]"
    assert_select "input#stock_expires_on[required]", 0
  end

  test "unit field explains that existing items keep their unit" do
    get new_stock_path
    assert_select "input#stock_unit[aria-describedby=?]", "stock_unit_hint"
    assert_select "#stock_unit_hint", text: /すでにある品目は登録済みの単位を使います/
  end

  # --- TICKET-013: 場所・箱の候補 ---

  test "location is a text input suggesting existing locations by name" do
    get new_stock_path
    assert_select "input#stock_location_name[type=text][list=stock-location-options][maxlength=?][autocomplete=off][data-location-input]", "50"
    assert_select "input#stock_location_name[required]", 0
    values = css_select("datalist#stock-location-options > option").map { |o| o["value"] }
    assert_equal Location.ordered.pluck(:name), values
  end

  test "box is a text input suggesting all boxes labelled with their location" do
    get new_stock_path
    assert_select "input#stock_box_name[type=text][list=stock-box-options][maxlength=?][autocomplete=off][data-box-input]", "50"
    assert_select "datalist#stock-box-options > option[value=?]", "食品ストック箱", text: "パントリー / 食品ストック箱"
    assert_select "datalist#stock-box-options > option[value=?]", "防災ボックス", text: "押し入れ / 防災ボックス"
    assert_equal Box.count, css_select("datalist#stock-box-options > option").size
  end

  test "each location with boxes has its own box datalist for narrowing" do
    get new_stock_path
    pantry = locations(:pantry)
    assert_select "datalist#stock-box-options-#{pantry.id}[data-location-name=?]", "パントリー" do
      assert_select "option[value=?]", "食品ストック箱", 1
      assert_select "option", 1
    end
    assert_select "datalist[data-location-name=?]", "冷蔵庫", 0 # 箱の無い場所は出さない
  end

  test "location and box fields explain how suggestions and creation work" do
    get new_stock_path
    assert_select "input#stock_location_name[aria-describedby=?]", "stock_location_name_hint"
    assert_select "#stock_location_name_hint", text: /新しい名前を入力すると追加されます/
    assert_select "input#stock_box_name[aria-describedby=?]", "stock_box_name_hint"
    assert_select "#stock_box_name_hint", text: /場所を入力すると、その場所の箱が候補になります/
  end

  test "box narrowing script is an inline nonce script bound to the data contract" do
    get new_stock_path
    script = css_select("script").map(&:text).find { |t| t.include?("data-box-input") }
    assert script, "narrowing script missing"
    %w[data-location-input data-box-input data-location-name stock-box-options].each { |token| assert_includes script, token }
  end

  test "suggested names are escaped" do
    Location.create!(name: "<b>物置</b>")
    get new_stock_path
    assert_not_includes response.body, "<b>物置</b>"
  end

  test "layout keeps the photo slot (TICKET-012)" do
    get new_stock_path
    assert_select "form [data-slot=photo]", 1
    assert_select "[data-slot=new-location]", 0
  end

  test "every icon on the form page is hidden from assistive technology" do
    get new_stock_path
    icons = css_select("[data-testid=stock-new] .material-symbols-outlined")
    assert icons.any?
    icons.each { |i| assert_equal "true", i["aria-hidden"] }
  end

  test "form page issues a fixed number of queries regardless of boxes" do
    count = lambda do
      n = 0
      cb = ->(*, p) { n += 1 unless p[:name] == "SCHEMA" || p[:cached] }
      ActiveSupport::Notifications.subscribed(cb, "sql.active_record") { get new_stock_path }
      n
    end
    baseline = count.call
    3.times { |i| Box.create!(name: "追加箱#{i}", location: Location.create!(name: "追加場所#{i}")) }
    assert_equal baseline, count.call
  end

  # --- 2.1 登録 ---

  test "POST /stocks creates the stock and redirects to the item page with a notice" do
    assert_difference -> { Item.count } => 1, -> { Stock.count } => 1 do
      post stocks_path, params: valid_params
    end

    item = Item.find_by!(name: "サバ缶")
    assert_redirected_to item_path(item)
    assert_equal "サバ缶を登録しました", flash[:notice]
    stock = item.stocks.sole
    assert_equal BigDecimal("3"), stock.quantity
    assert_equal boxes(:pantry_food_box), stock.box
  end

  test "notice is shown as a toast on the item page" do
    post stocks_path, params: valid_params
    follow_redirect!
    assert_response :success
    assert_select "[role=status]", text: /サバ缶を登録しました/
  end

  test "POST /stocks reuses an existing item by normalized name" do
    assert_no_difference -> { Item.count } do
      post stocks_path, params: valid_params(name: "　牛乳 ", box_name: "", location_name: "冷蔵庫")
    end
    assert_redirected_to item_path(items(:milk))
    assert_equal "牛乳を登録しました", flash[:notice]
  end

  test "strong parameters ignore unpermitted attributes" do
    post stocks_path, params: valid_params(item_id: items(:milk).id, category: "food", low_stock_threshold: "99")
    item = Item.find_by!(name: "サバ缶")
    assert_equal "other", item.category
    assert_nil item.low_stock_threshold
  end

  test "missing stock params is a bad request" do
    post stocks_path, params: { name: "x" }
    assert_response :bad_request
  end

  # --- 3.2 エラー ---

  test "invalid input re-renders the form with 422 and keeps entered values" do
    assert_no_difference %w[Item.count Stock.count] do
      post stocks_path, params: valid_params(name: "サバ缶", quantity: "-1", expires_on: "2027-02-30")
    end

    assert_response :unprocessable_entity
    assert_select "title", "備蓄を追加 - 在庫番"
    assert_select "input#stock_name[value=?]", "サバ缶"
    assert_select "input#stock_quantity[value=?]", "-1"
    assert_select "input#stock_location_name[value=?]", "パントリー"
    assert_select "input#stock_box_name[value=?]", "食品ストック箱"
  end

  test "error summary is announced and links to each invalid field" do
    post stocks_path, params: valid_params(name: "", quantity: "abc")

    assert_select "[data-testid=stock-form-errors][role=alert]", 1 do
      assert_select "*", text: /入力内容を確認してください/
      assert_select "a[href=?]", "#stock_name", text: "名前を入力してください"
      assert_select "a[href=?]", "#stock_quantity", text: "量は数字で入力してください"
    end
  end

  test "invalid fields are marked with aria-invalid and described by their error" do
    post stocks_path, params: valid_params(quantity: "abc")

    assert_select "input#stock_quantity[aria-invalid=true]" do |input|
      assert_includes input.first["aria-describedby"].split, "stock_quantity_error"
    end
    assert_select "#stock_quantity_error", "量は数字で入力してください"
    assert_select "input#stock_name[aria-invalid]", 0
    assert_select "#stock_name_error", 0
  end

  test "box name without a matching box asks for a location on the box field" do
    post stocks_path, params: valid_params(location_name: "", box_name: "どこかの箱")

    assert_response :unprocessable_entity
    assert_select "input#stock_box_name[aria-invalid=true]" do |input|
      assert_equal %w[stock_box_name_hint stock_box_name_error], input.first["aria-describedby"].split
    end
    assert_select "#stock_box_name_error", "新しい箱を作るときは場所も入力してください"
    assert_select "[data-testid=stock-form-errors] a[href=?]", "#stock_box_name"
  end

  test "new location and box are created and mentioned in the notice" do
    assert_difference -> { Location.count } => 1, -> { Box.count } => 1 do
      post stocks_path, params: valid_params(location_name: "物置", box_name: "工具箱")
    end
    assert_equal "サバ缶を登録しました（新しい場所「物置」・箱「工具箱」を追加）", flash[:notice]
    assert_equal "物置", Item.find_by!(name: "サバ缶").stocks.sole.location.name
  end

  test "full-width quantity is accepted" do
    post stocks_path, params: valid_params(quantity: "２．５")
    assert_equal BigDecimal("2.5"), Item.find_by!(name: "サバ缶").stocks.sole.quantity
  end

  test "strong parameters ignore legacy id fields" do
    post stocks_path, params: valid_params(location_name: "", box_name: "", location_id: locations(:fridge).id)
    assert_nil Item.find_by!(name: "サバ缶").stocks.sole.location
  end

  test "unit hint stays described alongside a unit error" do
    post stocks_path, params: valid_params(unit: "あ" * 11)
    assert_select "input#stock_unit[aria-invalid=true]" do |input|
      assert_equal %w[stock_unit_hint stock_unit_error], input.first["aria-describedby"].split
    end
  end

  test "no error summary on a fresh form" do
    get new_stock_path
    assert_select "[data-testid=stock-form-errors]", 0
    assert_select "[aria-invalid]", 0
  end

  test "entered values are escaped" do
    post stocks_path, params: valid_params(name: "<script>alert(1)</script>", quantity: "x")
    assert_not_includes response.body, "<script>alert(1)</script>"
  end
end
