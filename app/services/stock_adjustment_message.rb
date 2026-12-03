# StockAdjustment::Result を通知（flash の notice / alert）にする（TICKET-010）。
#
#   StockAdjustmentMessage.for(result) # => { notice: "牛乳を1本使いました（残り 1/4本）" }
module StockAdjustmentMessage
  LOW_STOCK_SUFFIX = "。在庫が少なくなりました。買い物リストに追加できます".freeze
  INVALID_AMOUNT = "量は0より大きい数（小数第2位まで）で指定してください".freeze

  module_function

  # @param result [StockAdjustment::Result]
  # @return [Hash{Symbol => String}] { notice: } または { alert: }
  def for(result)
    item = result.stock.item

    case result.status
    when :consumed
      message = "#{item.name}を#{label(result.amount, item)}使いました（残り #{label(result.stock.quantity, item)}）"
      message += LOW_STOCK_SUFFIX if item.low_stock?
      { notice: message }
    when :replenished
      { notice: "#{item.name}を#{label(result.amount, item)}補充しました（残り #{label(result.stock.quantity, item)}）" }
    when :empty
      { alert: "#{item.name}はもう残っていません" }
    when :invalid_amount
      { alert: INVALID_AMOUNT }
    when :too_large
      { alert: "#{item.name}をこれ以上補充できません（量が大きすぎます）" }
    else
      raise ArgumentError, "unknown status: #{result.status.inspect}"
    end
  end

  def label(quantity, item)
    QuantityLabel.call(quantity, item.unit, fractions: true)
  end
  private_class_method :label
end
