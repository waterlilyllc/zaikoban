class StocksController < ApplicationController
  # GET /stocks(?q=品名)
  #
  # @stocks: StockCardPresenter の配列（app/views/stocks/_stock_card.html.erb のインターフェース）。
  # 期限の近い順（期限なしは末尾）。item / location / box（とその場所）は一括読み込みで N+1 を避ける。
  def index
    today = Date.current
    stocks = Stock.includes(:item, :location, box: :location).by_expiry
    @stocks = stocks.map { |stock| StockCardPresenter.new(stock, today:) }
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
