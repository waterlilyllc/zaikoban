# 1 件の Stock を備蓄カード（app/views/stocks/_stock_card.html.erb）の
# 表示値へ変換するプレゼンタ。DB へは問い合わせず、渡された Stock と
# その関連（item / location / box）のみから値を算出する。
#
# 数量・期限の表記規則はホーム画面と共通のフォーマッタ（QuantityLabel /
# ExpiryLabel）に委譲する。
class StockCardPresenter
  DETAIL_URL_PLACEHOLDER = "#" # 品目が未保存（ダミーデータ）のときの詳細リンク
  DEFAULT_LOCATION_ICON = "location_on"
  NO_LOCATION_LABEL = LocationLabel::UNSET
  LOCATION_SEPARATOR = " / "

  # @param stock [Stock] item を持つ Stock（未保存でもよい）
  # @param today [Date] 期限計算の基準日
  # @param item_total [Numeric, nil] 品目の在庫数量の合計（在庫状態の判定用）。
  #   一覧ではコントローラが 1 回の集計で求めて渡す。省略時は item.total_quantity（DB を参照する）
  def initialize(stock, today: Date.current, item_total: nil)
    @stock = stock
    @today = today
    @item_total = item_total
  end

  def name
    stock.item.name
  end

  # 品目が保存済みならアイテム詳細（/items/:id、TICKET-008）、未保存なら "#"
  def url
    item = stock.item
    item&.persisted? ? Rails.application.routes.url_helpers.item_path(item) : DETAIL_URL_PLACEHOLDER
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

  # 期限の状態バッジ（StockStatus 共通ルール）。期限なしは nil
  # @return [StockStatus::Badge, nil]
  def expiry_badge
    StockStatus.expiry_badge(days_until_expiry)
  end

  # 品目単位の在庫状態バッジ（在庫なし / 残りわずか / 十分）
  # @return [StockStatus::Badge]
  def level_badge
    @level_badge ||= StockStatus.level_badge(total: item_total, threshold: stock.item.low_stock_threshold)
  end

  # 在庫なし・残りわずかのときだけカードに表示する（十分は表示しない）
  def show_level_badge?
    level_badge.tone != :enough
  end

  private

  attr_reader :stock, :today

  def item_total
    @item_total ||= stock.item.total_quantity
  end

  def days_until_expiry
    ExpiryLabel.days_until(stock.expires_on, today:)
  end

  # 未保存の Stock では before_validation による場所補完が走らないため、箱の所属場所も見る
  def location
    stock.location || stock.box&.location
  end
end
