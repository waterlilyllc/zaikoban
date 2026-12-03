class HomeDashboard
  # 数量と単位を表示用の文字列にする（例: 2.0, "ロール" → "2ロール"、1.5, "kg" → "1.5kg"）。
  # 規則は共通フォーマッタ QuantityLabel（小数表記）に委譲する。
  module QuantityFormat
    # @param quantity [Numeric]
    # @param unit [String, nil]
    # @return [String]
    def self.call(quantity, unit)
      QuantityLabel.call(quantity, unit)
    end
  end
end
