require "test_helper"

class StocksViewTest < ActionView::TestCase
  fixtures :all

  StockCardStub = Struct.new(:name, :location_name, :location_icon, :image_url, :remaining_label,
                             :expiry_label, :expiry_tone, :url, keyword_init: true)

  # stocks/index は相対 partial 名（render "header" 等）を使うため、
  # StocksController 配下として描画されるよう controller_path を合わせる
  setup do
    controller.controller_path = "stocks"
    @search = StockSearch.new(nil)
    @autofocus_search = false
  end

  def build_stock(**overrides)
    StockCardStub.new(
      name: "牛乳",
      location_name: "冷蔵庫",
      location_icon: "kitchen",
      image_url: "/images/milk.jpg",
      remaining_label: "1/4",
      expiry_label: "残り2日",
      expiry_tone: :danger,
      url: nil,
      **overrides
    )
  end

  test "index provides the page title via content_for" do
    @stocks = []
    render template: "stocks/index"
    assert_equal "備蓄一覧 - 在庫番", view.content_for(:title)
  end

  test "index renders one card per stock and hides the empty state" do
    @stocks = [build_stock, build_stock(name: "トイレットペーパー", location_name: "納戸")]
    render template: "stocks/index"

    assert_select "main[data-testid=stock-list] article[data-testid=stock-card]", 2
    assert_select "main[data-testid=stock-list] h2", text: "牛乳"
    assert_select "main[data-testid=stock-list] h2", text: "トイレットペーパー"
    assert_select "[data-testid=stock-list-empty]", 0
  end

  [[], [:one_stock]].each do |fixture|
    test "every button has an explicit type and every icon is hidden from AT (#{fixture.size} stocks)" do
      @stocks = fixture.map { build_stock }
      render template: "stocks/index"

      buttons = css_select("button")
      assert buttons.any?
      buttons.each { |b| assert_includes %w[button submit reset], b["type"], "button without type: #{b}" }

      icons = css_select(".material-symbols-outlined")
      assert icons.any?
      icons.each { |i| assert_equal "true", i["aria-hidden"], "icon not hidden: #{i.text}" }
    end
  end

  test "index renders the empty state when there are no stocks" do
    @stocks = []
    render template: "stocks/index"
    assert_select "main[data-testid=stock-list] [data-testid=stock-list-empty]", 1 do
      assert_select "span.material-symbols-outlined", "inventory_2"
      assert_select "p", text: "まだ備蓄が登録されていません"
    end
    assert_select "[data-testid=stock-card]", 0
  end

  test "stock card renders the FIX card structure" do
    render partial: "stocks/stock_card", locals: { stock: build_stock }

    assert_select "article[data-testid=stock-card]", 1 do
      assert_select "img[src=?][alt=?]", "/images/milk.jpg", ""
      assert_select "h2", "牛乳"
      assert_select "span", text: "冷蔵庫"
      assert_select "span.material-symbols-outlined", text: "kitchen"
      assert_select "span.material-symbols-outlined", text: "chevron_right"
      assert_select "span", text: "1/4"
      assert_select "span", text: "残り"
      assert_select "[data-testid=stock-card-expiry]", "残り2日"
    end
  end

  test "stock card has a full-card detail link labelled with the stock name" do
    render partial: "stocks/stock_card", locals: { stock: build_stock }
    assert_select "article > a[data-testid=stock-card-link][href=?][aria-label=?]", "#", "牛乳の詳細"
    assert_select "a[data-testid=stock-card-link][class*=?]", "inset-0"
  end

  test "stock card detail link uses the given url" do
    render partial: "stocks/stock_card", locals: { stock: build_stock, url: "/stocks/1" }
    assert_select "a[data-testid=stock-card-link][href=?]", "/stocks/1"
  end

  test "stock card 使った button is an async-ready button above the card link" do
    render partial: "stocks/stock_card", locals: { stock: build_stock }
    assert_select "div.relative.z-10 > button[type=button][data-testid=stock-card-use-button][data-stock-action=use]", "使った"
  end

  test "stock card renders a placeholder when image_url is nil" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(image_url: nil) }
    assert_select "img", 0
    assert_select "[data-testid=stock-card-image-placeholder][aria-hidden=true]", 1
  end

  test "stock card omits the expiry badge when expiry_label is nil" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(expiry_label: nil) }
    assert_select "[data-testid=stock-card-expiry]", 0
  end

  test "stock card escapes the stock name" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(name: "<script>alert(1)</script>") }
    assert_not_includes rendered, "<script>alert(1)</script>"
    assert_select "h2", "<script>alert(1)</script>"
  end

  # --- TICKET-006 ---

  {
    danger: %w[bg-error-container text-on-error-container],
    warning: %w[bg-tertiary-fixed text-on-tertiary-fixed],
    normal: %w[bg-surface-container-high text-on-surface-variant]
  }.each do |tone, classes|
    test "expiry badge uses token colors for #{tone} tone" do
      render partial: "stocks/stock_card", locals: { stock: build_stock(expiry_tone: tone) }
      assert_select "[data-testid=stock-card-expiry][data-tone=?]", tone.to_s do |badge|
        classes.each { |c| assert_includes badge.first["class"].split, c }
      end
    end
  end

  test "expiry badge falls back to normal colors for an unknown tone" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(expiry_tone: nil) }
    assert_select "[data-testid=stock-card-expiry][class*=?]", "bg-surface-container-high"
  end

  test "stock card shows the location icon given by the stock" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(location_icon: "inventory_2") }
    assert_select "span.material-symbols-outlined", text: "inventory_2"
    assert_select "span.material-symbols-outlined", text: "kitchen", count: 0
  end

  test "stock card links to stock.url when no url local is given" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(url: "/stocks/9") }
    assert_select "a[data-testid=stock-card-link][href=?]", "/stocks/9"
  end

  test "url local takes precedence over stock.url" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(url: "/stocks/9"), url: "/x" }
    assert_select "a[data-testid=stock-card-link][href=?]", "/x"
  end

  test "stock card link shows a focus ring for keyboard users" do
    render partial: "stocks/stock_card", locals: { stock: build_stock }
    link_classes = css_select("a[data-testid=stock-card-link]").first["class"].split
    assert_includes link_classes, "focus-visible:ring-2"
    assert_includes link_classes, "focus-visible:ring-primary"
  end

  test "index renders presenter-wrapped stored stocks" do
    today = Date.current
    @stocks = Stock.includes(:item, :location, box: :location).by_expiry.map { |s| StockCardPresenter.new(s, today:) }
    render template: "stocks/index"

    assert_select "article[data-testid=stock-card]", Stock.count
    assert_select "h2", text: "牛乳"
    assert_select "span", text: "押し入れ / 防災ボックス"
  end
end
