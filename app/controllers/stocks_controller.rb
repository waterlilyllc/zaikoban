class StocksController < ApplicationController
  # GET /stocks(?q=品名&filter=expiring|restock|unstored&focus=search)
  #
  # @search: StockSearch（品名検索。q が空・文字列以外なら検索なし）
  # @filter: StockFilter（状態での絞り込み。未知の値は無視。q と AND で組み合わせる）
  # @stocks: StockCardPresenter の配列（app/views/stocks/_stock_card.html.erb のインターフェース）。
  #          期限の近い順（期限なしは末尾）。item / location / box（とその場所）は一括読み込みで N+1 を避ける。
  #          在庫状態（品目単位）の判定に使う品目ごとの数量合計は、1 回の集計クエリで求めて渡す。
  # @autofocus_search: focus=search のとき検索欄に autofocus を付ける（ホームからの導線）
  def index
    today = Date.current
    @search = StockSearch.new(params[:q])
    @filter = StockFilter.new(params[:filter], today:)
    stocks = @filter.call(@search.call(Stock.includes(:item, :location, box: :location).by_expiry)).to_a
    totals = item_totals(stocks)
    @stocks = stocks.map { |stock| StockCardPresenter.new(stock, today:, item_total: totals.fetch(stock.item_id, 0)) }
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

  private

  # @return [Hash{Integer => BigDecimal}] item_id => 在庫数量の合計（表示中の品目のみ。0 件なら問い合わせない）
  def item_totals(stocks)
    item_ids = stocks.map(&:item_id).uniq
    return {} if item_ids.empty?

    Stock.where(item_id: item_ids).group(:item_id).sum(:quantity)
  end
end
