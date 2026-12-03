class HomeDashboard
  # 補充カード 1 件分の表示データ。
  #
  # @!attribute name [String] 品名
  # @!attribute quantity [Numeric] 現在の数量
  # @!attribute threshold [Numeric] 目安数量（これを下回ると補充対象）
  # @!attribute unit [String, nil] 単位
  RestockItem = Data.define(:name, :quantity, :threshold, :unit) do
    def quantity_label
      QuantityFormat.call(quantity, unit)
    end

    def threshold_label
      QuantityFormat.call(threshold, unit)
    end
  end
end
