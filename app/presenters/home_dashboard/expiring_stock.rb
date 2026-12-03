class HomeDashboard
  # 期限カード 1 件分の表示データ。
  #
  # @!attribute id [Integer, nil] 保存済み Item の id（詳細リンク用）。デモなど DB に無いものは nil（TICKET-008）
  # @!attribute name [String] 品名
  # @!attribute quantity [Numeric] 数量
  # @!attribute unit [String, nil] 単位
  # @!attribute location_name [String, nil] 収納場所（未設定なら nil）
  # @!attribute expires_on [Date] 期限日
  # @!attribute days_left [Integer] 基準日から期限日までの日数（期限切れは負）
  ExpiringStock = Data.define(:id, :name, :quantity, :unit, :location_name, :expires_on, :days_left)

  class ExpiringStock
    # この日数以下なら警告色で表示する（共通ルール ExpiryLabel と同じ値）
    URGENT_DAYS = ExpiryLabel::URGENT_DAYS

    def days_left_label
      ExpiryLabel.text(days_left)
    end

    def urgent?
      ExpiryLabel.urgent?(days_left)
    end

    # 期限の状態バッジ（一覧カードと共通の 3 段階、TICKET-019）
    def expiry_badge
      StockStatus.expiry_badge(days_left)
    end

    def location_label
      location_name.presence || UNSET_LOCATION_LABEL
    end

    def quantity_label
      QuantityFormat.call(quantity, unit)
    end
  end
end
