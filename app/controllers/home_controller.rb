class HomeController < ApplicationController
  # GET /
  # 表示データは HomeDashboard 経由で受け取る。データは DB の実データ（TICKET-025）。
  # 件数・カードは備蓄一覧の絞り込み（StockFilter）と同じ条件で作る（HomeDashboard::DatabaseSource）。
  def index
    @dashboard = HomeDashboard.new(source: HomeDashboard::DatabaseSource.new(today: Date.current))
  end
end
