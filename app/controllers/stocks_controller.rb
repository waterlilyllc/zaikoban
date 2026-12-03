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

  # GET /stocks/new(?name=…&location_name=…&box_name=…) — 追加フォーム（TICKET-011）
  # クエリは入力済みの値にする:
  #   name                    — アイテム詳細の「在庫を追加する」から（TICKET-018）
  #   location_name / box_name — 完了バナーの「続けて追加」から（TICKET-014）
  def new
    @registration = StockRegistration.new(prefill_params)
    load_form_options
  end

  # POST /stocks — 追加（TICKET-011）。品目の find-or-create と在庫の作成は StockRegistration が行う。
  # 成功: 品目詳細へ 303 でリダイレクトし、トースト（notice）で通知する（遷移規則は TICKET-014 の design.md）。
  #       品目詳細には次の操作（続けて追加・一覧へ）の完了バナーを出す（flash[:stock_registered]）
  # 失敗: 422 でフォームを再表示する（エラー概要と各欄のエラー）
  def create
    @registration = StockRegistration.new(registration_params)
    if @registration.save
      redirect_to item_path(@registration.item), status: :see_other, notice: registration_notice(@registration),
                                                 flash: { stock_registered: follow_up_flash(@registration.stock) }
    else
      load_form_options
      render :new, status: :unprocessable_entity
    end
  end

  private

  # 入力済みにできるのは品名・場所名・箱名だけ（スカラー以外は permit で落ちる。空は nil）
  PREFILL_KEYS = %i[name location_name box_name].freeze
  def prefill_params
    params.slice(*PREFILL_KEYS).permit(*PREFILL_KEYS).to_h.transform_values(&:presence)
  end

  def registration_params
    params.require(:stock).permit(:name, :quantity, :unit, :expires_on, :location_name, :box_name)
  end

  # "サバ缶を登録しました" / "サバ缶を登録しました（新しい場所「物置」を追加）"（TICKET-013）
  def registration_notice(registration)
    notice = "#{registration.item.name}を登録しました"
    summary = registration.created_summary
    summary ? "#{notice}（#{summary}）" : notice
  end

  # 完了バナー（RegistrationFollowUp）で「続けて追加」に引き継ぐ場所名・箱名（場所は箱から補われる）
  def follow_up_flash(stock)
    { "location_name" => stock.location&.name, "box_name" => stock.box&.name }.compact
  end

  # 場所・箱の候補（名前順。箱は場所名と合わせて表示するため場所も一括で読み込む）
  def load_form_options
    @locations = Location.ordered.to_a
    @boxes = Box.includes(:location).ordered.to_a
  end

  # @return [Hash{Integer => BigDecimal}] item_id => 在庫数量の合計（表示中の品目のみ。0 件なら問い合わせない）
  def item_totals(stocks)
    item_ids = stocks.map(&:item_id).uniq
    return {} if item_ids.empty?

    Stock.where(item_id: item_ids).group(:item_id).sum(:quantity)
  end
end
