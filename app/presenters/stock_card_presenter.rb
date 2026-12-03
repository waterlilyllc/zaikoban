# 1 件の Stock を備蓄カード（app/views/stocks/_stock_card.html.erb）の
# 表示値へ変換するプレゼンタ。DB へは問い合わせず、渡された Stock と
# その関連（item / location / box）のみから値を算出する。
class StockCardPresenter
  DETAIL_URL_PLACEHOLDER = "#" # 詳細画面は TICKET-008
  DEFAULT_LOCATION_ICON = "location_on"
  NO_LOCATION_LABEL = "場所未設定"
  LOCATION_SEPARATOR = " / "
  # quantity は decimal(10,2) のため 1/3・2/3 は 0.33・0.67 に丸められて保存される
  FRACTIONS = {
    BigDecimal("0.25") => "1/4",
    BigDecimal("0.33") => "1/3",
    BigDecimal("0.5") => "1/2",
    BigDecimal("0.67") => "2/3",
    BigDecimal("0.75") => "3/4"
  }.freeze
  DANGER_WITHIN_DAYS = 3
  WARNING_WITHIN_DAYS = 7

  # @param stock [Stock] item を持つ Stock（未保存でもよい）
  # @param today [Date] 期限計算の基準日
  def initialize(stock, today: Date.current)
    @stock = stock
    @today = today
  end

  def name
    stock.item.name
  end

  def url
    DETAIL_URL_PLACEHOLDER
  end

  # 画像カラムが無いため常に nil（カードはプレースホルダ枠を表示する）
  def image_url
    nil
  end

  # "冷蔵庫" / "納戸 / 防災ボックス" / "場所未設定"
  def location_name
    names = [location&.name, stock.box&.name].compact_blank
    names.any? ? names.join(LOCATION_SEPARATOR) : NO_LOCATION_LABEL
  end

  def location_icon
    location&.icon.presence || DEFAULT_LOCATION_ICON
  end

  # 数量 + 単位。整数 "3" / 分数 "1/4" / 帯分数 "1 1/2" / 小数 "1.2"
  def remaining_label
    "#{format_quantity(stock.quantity.to_d)}#{stock.item.unit.presence}"
  end

  # "期限切れ" / "今日まで" / "残りN日"。期限なしは nil
  def expiry_label
    return if days_until_expiry.nil?

    if days_until_expiry.negative?
      "期限切れ"
    elsif days_until_expiry.zero?
      "今日まで"
    else
      "残り#{days_until_expiry}日"
    end
  end

  # 期限の緊急度。:danger（期限切れ〜残り3日）/ :warning（〜残り7日）/ :normal / nil（期限なし）
  def expiry_tone
    return if days_until_expiry.nil?

    if days_until_expiry <= DANGER_WITHIN_DAYS
      :danger
    elsif days_until_expiry <= WARNING_WITHIN_DAYS
      :warning
    else
      :normal
    end
  end

  private

  attr_reader :stock, :today

  def days_until_expiry
    return @days_until_expiry if defined?(@days_until_expiry)

    @days_until_expiry = stock.expires_on && (stock.expires_on - today).to_i
  end

  def format_quantity(quantity)
    whole = quantity.floor
    fraction = FRACTIONS[quantity - whole]

    if quantity == whole
      whole.to_s
    elsif fraction
      whole.zero? ? fraction : "#{whole} #{fraction}"
    else
      quantity.to_s("F")
    end
  end

  # 未保存の Stock では before_validation による場所補完が走らないため、箱の所属場所も見る
  def location
    stock.location || stock.box&.location
  end
end
