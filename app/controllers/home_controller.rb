class HomeController < ApplicationController
  # GET /
  # 表示データは HomeDashboard 経由で受け取る。TICKET-003 では固定のデモデータを使う。
  # 実データ化するときは、同じ契約を満たすデータソースをここで差し替える。
  def index
    @dashboard = HomeDashboard.new(source: HomeDashboard::DemoSource.new)
  end
end
