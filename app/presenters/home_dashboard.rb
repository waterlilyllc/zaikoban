# ホーム画面に表示するデータの presenter（TICKET-003）。
#
# view はこのクラスと値オブジェクト（Summary / ExpiringStock / RestockItem /
# UnstoredStock）だけに依存し、ActiveRecord には依存しない。
#
# データソース契約: source は次のメソッドに応答する任意のオブジェクト。
#   #summary         -> HomeDashboard::Summary（カード件数ではなく総件数）
#   #expiring_stocks -> Array<HomeDashboard::ExpiringStock>（順不同）
#   #restock_items   -> Array<HomeDashboard::RestockItem>
#   #unstored_stocks -> Array<HomeDashboard::UnstoredStock>
# HomeController は HomeDashboard::DatabaseSource（DB の実データ、TICKET-025）を渡す。
# テストでは同じ契約を満たすスタブを渡せる。
class HomeDashboard
  # 収納場所が無い在庫の表示文言
  UNSET_LOCATION_LABEL = LocationLabel::UNSET

  # @param source [#summary, #expiring_stocks, #restock_items, #unstored_stocks]
  def initialize(source:)
    @source = source
  end

  # @return [HomeDashboard::Summary]
  def summary
    @source.summary
  end

  # @return [Array<HomeDashboard::ExpiringStock>] 期限の近い順（同日は品名順）
  def expiring_stocks
    @source.expiring_stocks.sort_by { |stock| [stock.expires_on, stock.name] }.freeze
  end

  # @return [Array<HomeDashboard::RestockItem>]
  def restock_items
    @source.restock_items.dup.freeze
  end

  # @return [Array<HomeDashboard::UnstoredStock>]
  def unstored_stocks
    @source.unstored_stocks.dup.freeze
  end
end
