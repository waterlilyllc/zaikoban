# 1 件の Stock を備蓄カード（app/views/stocks/_stock_card.html.erb）の
# 表示値へ変換するプレゼンタ。DB へは問い合わせず、渡された Stock と
# その関連（item / location / box）のみから値を算出する。
#
# 数量・期限の表記規則はホーム画面と共通のフォーマッタ（QuantityLabel /
# ExpiryLabel）に委譲する。
class StockCardPresenter
  DETAIL_URL_PLACEHOLDER = "#" # 詳細画面は TICKET-008
  DEFAULT_LOCATION_ICON = "location_on"
  NO_LOCATION_LABEL = HomeDashboard::UNSET_LOCATION_LABEL
  LOCATION_SEPARATOR = " / "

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
    QuantityLabel.call(stock.quantity, stock.item.unit, fractions: true)
  end

  # "期限切れ" / "今日まで" / "残りN日"。期限なしは nil
  def expiry_label
    ExpiryLabel.text(days_until_expiry)
  end

  # :danger（期限切れ〜残り3日）/ :warning（〜残り7日）/ :normal / nil（期限なし）
  def expiry_tone
    ExpiryLabel.tone(days_until_expiry)
  end

  private

  attr_reader :stock, :today

  def days_until_expiry
    ExpiryLabel.days_until(stock.expires_on, today:)
  end

  # 未保存の Stock では before_validation による場所補完が走らないため、箱の所属場所も見る
  def location
    stock.location || stock.box&.location
  end
end
