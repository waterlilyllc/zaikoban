class StocksController < ApplicationController
  # GET /stocks(?q=品名&focus=search)
  #
  # @search: StockSearch（品名検索。q が空・文字列以外なら検索なし）
  # @stocks: StockCardPresenter の配列（app/views/stocks/_stock_card.html.erb のインターフェース）。
  #          期限の近い順（期限なしは末尾）。item / location / box（とその場所）は一括読み込みで N+1 を避ける。
  # @autofocus_search: focus=search のとき検索欄に autofocus を付ける（ホームからの導線）
  #
  # filter パラメータ（カテゴリ / 期限での絞り込み）は TICKET-019 で対応するため、現状は無視する。
  def index
    today = Date.current
    @search = StockSearch.new(params[:q])
    stocks = @search.call(Stock.includes(:item, :location, box: :location).by_expiry)
    @stocks = stocks.map { |stock| StockCardPresenter.new(stock, today:) }
    @autofocus_search = params[:focus] == "search"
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
