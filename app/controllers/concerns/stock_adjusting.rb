# 在庫の使う・補充コントローラ（Stocks::ConsumptionsController / ReplenishmentsController）の共通処理（TICKET-010）。
#
# 在庫を読み込み（無ければ 404）、StockAdjustment の操作を実行し、結果をトーストにして
# 操作元（同一ホストの Referer）へ 303 で戻る。分からなければ品目の詳細へ戻る。
module StockAdjusting
  extend ActiveSupport::Concern

  private

  # @param operation [Symbol] StockAdjustment のメソッド名（:consume / :replenish）
  def adjust_stock(operation)
    stock = Stock.includes(:item).find(params[:stock_id])
    result = StockAdjustment.public_send(operation, stock, amount: params[:amount])
    redirect_back_or_to item_path(stock.item), status: :see_other, allow_other_host: false,
                                               **StockAdjustmentMessage.for(result)
  end
end
