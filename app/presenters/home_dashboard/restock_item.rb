class HomeDashboard
  # 補充カード 1 件分の表示データ。
  #
  # @!attribute id [Integer, nil] 保存済み Item の id（詳細リンク用）。デモなど DB に無いものは nil（TICKET-008）
  # @!attribute name [String] 品名
  # @!attribute quantity [Numeric] 現在の数量
  # @!attribute threshold [Numeric] 目安数量（これを下回ると補充対象）
  # @!attribute unit [String, nil] 単位
  RestockItem = Data.define(:id, :name, :quantity, :threshold, :unit) do
    def quantity_label
      QuantityFormat.call(quantity, unit)
    end

    def threshold_label
      QuantityFormat.call(threshold, unit)
    end

    # 在庫状態バッジ（在庫なし / 残りわずか、TICKET-019）
    def level_badge
      StockStatus.level_badge(total: quantity, threshold:)
    end
  end
end
