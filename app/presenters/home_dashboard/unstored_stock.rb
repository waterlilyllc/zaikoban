class HomeDashboard
  # しまい待ち（購入済み・収納場所未設定）カード 1 件分の表示データ。
  #
  # @!attribute id [Integer, nil] 保存済み Item の id（詳細リンク用）。デモなど DB に無いものは nil（TICKET-008）
  # @!attribute name [String] 品名
  # @!attribute quantity [Numeric] 数量
  # @!attribute unit [String, nil] 単位
  UnstoredStock = Data.define(:id, :name, :quantity, :unit) do
    def quantity_label
      QuantityFormat.call(quantity, unit)
    end

    # しまい待ちは定義上つねに場所未設定
    def location_label
      UNSET_LOCATION_LABEL
    end
  end
end
