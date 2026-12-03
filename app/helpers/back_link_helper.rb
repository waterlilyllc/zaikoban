# 画面左上の戻るリンク（TICKET-014）のヘルパ。
#
# 戻り先の検証は BackLink.resolve が行う（return_to → 同一ホストの Referer、許可した画面だけ）。
#
#   <% back = back_link(default: stocks_path, from: %w[home#index stocks#index]) %>
#   <%= link_to back.path, aria: { label: back.label }, data: { testid: "back-link" } do %>…<% end %>
module BackLinkHelper
  # @param default [String] 候補が無い・不正なときの戻り先
  # @param from [Array<String>] 戻り先として認める "controller#action"
  # @return [BackLink]
  def back_link(default:, from: [])
    BackLink.resolve(default:, allowed: from, return_to: params[:return_to], referer: request.referer,
                     base_url: request.base_url, current_path: request.path)
  end
end
