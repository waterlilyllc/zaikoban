class HomeDashboard
  # 数量と単位を表示用の文字列にする（例: 2.0, "ロール" → "2ロール"、1.5, "kg" → "1.5kg"）。
  module QuantityFormat
    # @param quantity [Numeric]
    # @param unit [String, nil]
    # @return [String]
    def self.call(quantity, unit)
      decimal = BigDecimal(quantity.to_s)
      number = decimal.frac.zero? ? decimal.to_i.to_s : decimal.to_s("F")
      "#{number}#{unit}"
    end
  end
end
