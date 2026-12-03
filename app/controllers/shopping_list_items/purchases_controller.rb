module ShoppingListItems
  # 買い物リスト項目の購入状態（単数リソース purchase）を切り替える（TICKET-016）。
  #
  #   POST   /shopping_list/:shopping_list_item_id/purchase → 購入済みにする
  #   DELETE /shopping_list/:shopping_list_item_id/purchase → 未購入に戻す
  #
  # 目的の状態をメソッドで指定するため冪等（二重送信でも状態が反転しない）。
  # 結果は flash（TICKET-020 のトースト）で通知し、303 で一覧の該当項目へ戻す。
  # 在庫（Stock）の補充は行わない（TICKET-017 / 010）。
  class PurchasesController < ApplicationController
    include ActionView::RecordIdentifier

    before_action :set_shopping_list_item

    def create
      @shopping_list_item.mark_purchased! unless @shopping_list_item.purchased?
      redirect_to_list notice: "#{@shopping_list_item.name}を購入済みにしました"
    end

    def destroy
      @shopping_list_item.mark_unpurchased! if @shopping_list_item.purchased?
      redirect_to_list notice: "#{@shopping_list_item.name}を未購入に戻しました"
    rescue ActiveRecord::RecordInvalid => e
      redirect_to_list alert: unpurchase_failure_message(duplicate: e.record.errors.of_kind?(:item_id, :taken))
    rescue ActiveRecord::RecordNotUnique
      # モデルの検証を通過した後の競合（DB の部分一意インデックス違反）
      redirect_to_list alert: unpurchase_failure_message(duplicate: true)
    end

    private

    def set_shopping_list_item
      @shopping_list_item = ShoppingListItem.find(params[:shopping_list_item_id])
    end

    def redirect_to_list(flash_messages)
      redirect_to shopping_list_items_path(anchor: dom_id(@shopping_list_item)), status: :see_other, **flash_messages
    end

    def unpurchase_failure_message(duplicate:)
      name = @shopping_list_item.name
      duplicate ? "#{name}は未購入リストにすでにあるため、未購入に戻せませんでした" : "#{name}を未購入に戻せませんでした"
    end
  end
end
