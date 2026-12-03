class ShoppingListItemsController < ApplicationController
  # 購入済みセクションに表示する最新件数
  PURCHASED_LIMIT = 20

  # GET /shopping_list
  #
  # @unpurchased: 未購入の ShoppingListItemPresenter（登録の古い順）
  # @purchased:   購入済みの ShoppingListItemPresenter（購入日時の新しい順、最新 PURCHASED_LIMIT 件）
  def index
    @unpurchased = present(ShoppingListItem.unpurchased)
    @purchased = present(ShoppingListItem.purchased.limit(PURCHASED_LIMIT))
  end

  private

  # item と在庫（在庫合計・少なめ判定に使う）を事前読み込みし、項目数に依らずクエリ数を一定にする
  def present(scope)
    scope.includes(item: :stocks).map { |entry| ShoppingListItemPresenter.new(entry) }
  end
end
