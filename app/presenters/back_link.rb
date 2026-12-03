# 戻るリンクの戻り先とラベル（TICKET-014）。
#
# 戻り先の候補（return_to パラメータ → 同一ホストの Referer の順）を検証し、
# 最初に通った候補を使う。どれも通らなければ既定の戻り先を使う。
# 候補は次をすべて満たすときだけ採用する（オープンリダイレクト・自画面へのリンクを作らない）:
#   - 文字列で、MAX_LENGTH 以下、制御文字・空白・バックスラッシュを含まない
#   - return_to: "/" で始まる相対パス（"//" は不可、scheme / host を持たない）
#     Referer:   scheme・host・port が base_url と同じ
#   - GET のルートに一致し、その "controller#action" が allowed に含まれる
#   - パスが表示中の画面（current_path）と異なる
# 戻り先にはクエリ（一覧の検索・絞り込み）を残し、フラグメントは捨てる。
#
#   BackLink.resolve(default: "/stocks", allowed: %w[home#index stocks#index],
#                    return_to: params[:return_to], referer: request.referer,
#                    base_url: request.base_url, current_path: request.path)
#   # => #<data BackLink path="/", label="ホームへ戻る">
class BackLink < Data.define(:path, :label)
  # 戻り先の画面 → リンクのラベル（行き先で読み上げる）
  LABELS = {
    "home#index" => "ホームへ戻る",
    "stocks#index" => "備蓄一覧へ戻る",
    "shopping_list_items#index" => "買い物リストへ戻る",
    "items#show" => "品目の詳細へ戻る"
  }.freeze
  FALLBACK_LABEL = "戻る".freeze
  MAX_LENGTH = 2048
  UNSAFE_CHARACTERS = /[[:cntrl:][:space:]\\]/

  class << self
    # @param default      [String] 既定の戻り先（アプリ内のパス）
    # @param allowed      [Array<String>] 認める戻り先の "controller#action"
    # @param return_to    [Object] params[:return_to]（文字列以外は無視）
    # @param referer      [String, nil] request.referer
    # @param base_url     [String] request.base_url
    # @param current_path [String] request.path
    # @return [BackLink]
    def resolve(default:, allowed:, base_url:, current_path:, return_to: nil, referer: nil)
      candidates = [relative_path(return_to), same_origin_path(referer, base_url)]
      candidates.each do |path|
        next if path.nil?

        destination = destination_of(path)
        return new(path:, label: LABELS.fetch(destination)) if allowed.include?(destination) &&
                                                               LABELS.key?(destination) &&
                                                               path_only(path) != current_path
      end
      new(path: default, label: LABELS.fetch(destination_of(default), FALLBACK_LABEL))
    end

    private

    # @return [String, nil] "/stocks?filter=…"（return_to が安全な相対パスのとき）
    def relative_path(value)
      return unless safe_string?(value) && value.start_with?("/") && !value.start_with?("//")

      uri = parse(value)
      return if uri.nil? || uri.scheme || uri.host

      path_with_query(uri)
    end

    # @return [String, nil] Referer が base_url と同じ scheme・host・port のときのパス
    def same_origin_path(value, base_url)
      return unless safe_string?(value)

      uri = parse(value)
      base = parse(base_url)
      return if uri.nil? || base.nil? || !uri.is_a?(URI::HTTP)
      return unless [uri.scheme, uri.host, uri.port] == [base.scheme, base.host, base.port]

      path_with_query(uri)
    end

    def safe_string?(value)
      value.is_a?(String) && value.length <= MAX_LENGTH && !value.match?(UNSAFE_CHARACTERS)
    end

    def parse(value)
      URI.parse(value)
    rescue URI::InvalidURIError
      nil
    end

    def path_with_query(uri)
      path = uri.path.presence || "/"
      uri.query ? "#{path}?#{uri.query}" : path
    end

    def path_only(path)
      path.split("?", 2).first
    end

    # @return [String, nil] "stocks#index"（GET のルートに無ければ nil）
    def destination_of(path)
      route = Rails.application.routes.recognize_path(path_only(path), method: :get)
      "#{route[:controller]}##{route[:action]}"
    rescue ActionController::RoutingError
      nil
    end
  end
end
