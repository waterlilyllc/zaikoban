require "test_helper"

class StocksViewTest < ActionView::TestCase
  StockCardStub = Struct.new(:name, :location_name, :image_url, :remaining_label, :expiry_label, keyword_init: true)

  # stocks/index は相対 partial 名（render "header" 等）を使うため、
  # StocksController 配下として描画されるよう controller_path を合わせる
  setup { controller.controller_path = "stocks" }

  test "index provides the page title via content_for" do
    @stocks = []
    render template: "stocks/index"
    assert_equal "備蓄一覧 - 在庫番", view.content_for(:title)
  end
end
