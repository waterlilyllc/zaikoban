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

  # GET /stocks/:id
  # 詳細画面のプレースホルダ（TICKET-004）。TICKET-008 で置き換える。
  # params[:id] は参照しない（DB も見ない）。
  def show
  end

  # GET /stocks/new
  # 追加フォームのプレースホルダ（TICKET-004）。TICKET-011 で置き換える。
  def new
  end
end
