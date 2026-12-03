class ItemDetailPresenter
  # 内訳リストの 1 行（items/_breakdown_row の locals `row`）。
  #
  # 行 partial が使う契約は location_name / location_icon / quantity_label /
  # expiry_label / expiry_tone のみ。TICKET-009 は同じメソッドを持つ値
  # （場所・箱ごとの小計など）を渡すか、行 partial を差し替えて拡張する。
  #
  # @!attribute stock_id [Integer, nil]
  # @!attribute location_name [String] "場所 / 箱" / "場所" / "場所未設定"
  # @!attribute location_icon [String] Material Symbols のアイコン名
  # @!attribute quantity_label [String] 数量 + 単位（分数表記）
  # @!attribute expires_on [Date, nil]
  # @!attribute expiry_label [String, nil] 期限なしは nil
  # @!attribute expiry_tone [Symbol, nil] 期限なしは nil
  BreakdownRow = Data.define(:stock_id, :location_name, :location_icon, :quantity_label,
                             :expires_on, :expiry_label, :expiry_tone)

  class BreakdownRow
    DEFAULT_LOCATION_ICON = "location_on"
    LOCATION_SEPARATOR = " / "

    # @param stock [Stock]
    # @param unit [String, nil] 品目の単位
    # @param today [Date]
    # @return [BreakdownRow]
    def self.from(stock, unit:, today:)
      # 未保存の Stock では場所補完が走らないため、箱の所属場所も見る
      location = stock.location || stock.box&.location
      names = [location&.name, stock.box&.name].compact_blank
      days_left = ExpiryLabel.days_until(stock.expires_on, today:)

      new(
        stock_id: stock.id,
        location_name: names.any? ? names.join(LOCATION_SEPARATOR) : HomeDashboard::UNSET_LOCATION_LABEL,
        location_icon: location&.icon.presence || DEFAULT_LOCATION_ICON,
        quantity_label: QuantityLabel.call(stock.quantity, unit, fractions: true),
        expires_on: stock.expires_on,
        expiry_label: ExpiryLabel.text(days_left),
        expiry_tone: ExpiryLabel.tone(days_left)
      )
    end
  end
end
