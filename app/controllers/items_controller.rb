class ItemsController < ApplicationController
  # GET /items/:id
  #
  # アイテム詳細（TICKET-008）。在庫・場所・箱（箱の所属場所）を事前読み込みし、
  # 在庫の件数に関わらずクエリ数を一定に保つ（合計量・期限・内訳はメモリ上で計算）。
  # 存在しない id は ActiveRecord::RecordNotFound → 404。
  #
  # @item   [Item]
  # @detail [ItemDetailPresenter] app/views/items/* のインターフェース
  # @follow_up [RegistrationFollowUp, nil] 在庫の追加直後だけ（完了バナー、TICKET-014）
  def show
    @follow_up = RegistrationFollowUp.from_flash(flash[:stock_registered])
    @item = Item.includes(stocks: [:location, { box: :location }]).find(params[:id])
    @detail = ItemDetailPresenter.new(@item, today: Date.current,
                                             in_shopping_list: ShoppingListItem.unpurchased_item_ids([@item.id]).include?(@item.id))
  end
end
