class StocksController < ApplicationController
  # GET /stocks
  #
  # @stocks: StockCardPresenter の配列（app/views/stocks/_stock_card.html.erb のインターフェース）。
  # 現状は DB に依存しないダミーデータ（DummyStocks）を表示する。DB 取得への置き換えは
  # TICKET-007 / 022 以降（例: Stock.includes(:item, :location, box: :location).by_expiry）。
  def index
    today = Date.current
    @stocks = DummyStocks.build(today:).map { |stock| StockCardPresenter.new(stock, today:) }
  end
end
