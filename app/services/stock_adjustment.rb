# 在庫（Stock）1 件を「使う」「補充する」（TICKET-010）。
#
#   StockAdjustment.consume(stock)                 # 1 使う（残りが 1 未満なら残り全部）
#   StockAdjustment.consume(stock, amount: "0.25") # 指定量を使う（残りを超える分は切り捨て）
#   StockAdjustment.replenish(stock)               # 1 補充する
#
# 数量の読み取りと更新は行ロック（with_lock = SELECT ... FOR UPDATE で再読み込み）の中で行う。
# 同時に操作されても、また古いインスタンスから操作しても、最新の値で計算するため、
# 0 未満にならず更新も取りこぼさない（DB の CHECK 制約 quantity >= 0 は最後の防波堤）。
module StockAdjustment
  DEFAULT_STEP = BigDecimal("1")
  SCALE = 2
  # stocks.quantity は decimal(10,2)。これ以上は保存できない
  LIMIT = BigDecimal("100000000")

  # @!attribute status [Symbol] :consumed / :replenished / :empty / :invalid_amount / :too_large
  # @!attribute stock [Stock] 操作後（失敗時は操作前）の在庫
  # @!attribute amount [BigDecimal, nil] 実際に増減した量（失敗時は nil）
  Result = Data.define(:status, :stock, :amount) do
    def success?
      %i[consumed replenished].include?(status)
    end
  end

  module_function

  # @param stock [Stock]
  # @param amount [String, Numeric, nil] 空なら DEFAULT_STEP
  # @return [Result]
  def consume(stock, amount: nil)
    step = parse_amount(amount)
    return Result.new(status: :invalid_amount, stock:, amount: nil) unless step

    # ブロックからの return（トランザクションの暗黙コミット）を避け、値で返す
    stock.with_lock do
      if stock.quantity.positive?
        used = [step, stock.quantity].min
        stock.update!(quantity: stock.quantity - used)
        Result.new(status: :consumed, stock:, amount: used)
      else
        Result.new(status: :empty, stock:, amount: nil)
      end
    end
  end

  # @param stock [Stock]
  # @param amount [String, Numeric, nil] 空なら DEFAULT_STEP
  # @return [Result]
  def replenish(stock, amount: nil)
    step = parse_amount(amount)
    return Result.new(status: :invalid_amount, stock:, amount: nil) unless step

    stock.with_lock do
      if stock.quantity + step < LIMIT
        stock.update!(quantity: stock.quantity + step)
        Result.new(status: :replenished, stock:, amount: step)
      else
        Result.new(status: :too_large, stock:, amount: nil)
      end
    end
  end

  # 全角の数字・ピリオドは NFKC で半角にする。
  # @param amount [String, Numeric, nil]
  # @return [BigDecimal, nil] 空なら DEFAULT_STEP。正の有限値・小数第 SCALE 位までなら値、それ以外は nil
  def parse_amount(amount)
    text = amount.to_s.unicode_normalize(:nfkc).strip
    return DEFAULT_STEP if text.empty?

    value = BigDecimal(text, exception: false)
    return nil unless value&.finite? && value.positive? && value < LIMIT
    return nil unless value.round(SCALE) == value

    value
  end
end
