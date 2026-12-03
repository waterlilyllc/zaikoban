# 期限までの残り日数を表示文言・緊急度に変換する共通ルール（ホーム / 備蓄一覧で共有）。
#
#   ExpiryLabel.text(-1) # => "期限切れ"
#   ExpiryLabel.text(0)  # => "今日まで"
#   ExpiryLabel.text(5)  # => "残り5日"
#   ExpiryLabel.tone(2)  # => :danger（期限切れ〜残り3日）/ :warning（〜残り7日）/ :normal
module ExpiryLabel
  # この日数以下（期限切れを含む）なら至急（:danger）
  URGENT_DAYS = 3
  # この日数以下なら注意（:warning）
  WARNING_DAYS = 7

  module_function

  # @param expires_on [Date, nil]
  # @param today [Date]
  # @return [Integer, nil] 期限切れは負、期限なしは nil
  def days_until(expires_on, today: Date.current)
    expires_on && (expires_on - today).to_i
  end

  # @param days_left [Integer, nil]
  # @return [String, nil]
  def text(days_left)
    return if days_left.nil?

    if days_left.negative?
      "期限切れ"
    elsif days_left.zero?
      "今日まで"
    else
      "残り#{days_left}日"
    end
  end

  # @param days_left [Integer, nil]
  # @return [Symbol, nil] :danger / :warning / :normal、期限なしは nil
  def tone(days_left)
    return if days_left.nil?

    if days_left <= URGENT_DAYS
      :danger
    elsif days_left <= WARNING_DAYS
      :warning
    else
      :normal
    end
  end

  # @param days_left [Integer, nil]
  # @return [Boolean]
  def urgent?(days_left)
    tone(days_left) == :danger
  end
end
