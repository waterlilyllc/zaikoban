# 操作フィードバック用トースト（TICKET-020）のヘルパ。
#
# 表示経路は Rails 標準の flash。コントローラで次のように設定するだけで、
# レイアウトの shared/toasts がトーストとして描画する。
#
#   redirect_to item_path(item), notice: "牛乳を 1 本使いました"   # 成功（リダイレクト後）
#   flash.now[:alert] = "数量が在庫を超えています"                  # 失敗（同一リクエスト）
#
# 任意の view で単体描画する場合:
#   <%= render "shared/toast", type: :notice, message: "保存しました" %>
module ToastHelper
  # 種類ごとの振る舞い。配色クラスはトークンスキャン対象にするため view（shared/_toast）側に置く。
  # - notice: 支援技術へ控えめに通知し、4 秒で自動非表示
  # - alert : 即時通知し、読み逃しを防ぐため自動非表示しない
  TOAST_TYPES = {
    notice: { role: "status", live: "polite", icon: "check_circle", timeout: 4000 },
    alert: { role: "alert", live: nil, icon: "error", timeout: nil }
  }.freeze

  ToastMessage = Data.define(:type, :message)

  # flash（または Hash）を表示順（notice → alert）のトースト列に正規化する。
  #
  # @param source [ActionDispatch::Flash::FlashHash, Hash] 値は String または Array
  # @return [Array<ToastMessage>]
  def toast_messages(source = flash)
    entries = source.to_hash.transform_keys(&:to_sym)

    TOAST_TYPES.keys.flat_map do |type|
      Array(entries[type]).map(&:to_s).compact_blank.map { |message| ToastMessage.new(type: type, message: message) }
    end
  end

  # @param type [Symbol, String] :notice / :alert
  # @return [Hash] role / live / icon / timeout
  # @raise [ArgumentError] 未知の種類
  def toast_config(type)
    TOAST_TYPES.fetch(type.to_sym) { raise ArgumentError, "unknown toast type: #{type.inspect}" }
  end
end
