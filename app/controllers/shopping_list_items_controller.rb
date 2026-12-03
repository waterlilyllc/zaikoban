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

  # POST /shopping_list（TICKET-017）
  #
  # 他画面（アイテム詳細・ホームの補充カード）から品目を買い物リストへ追加する。
  # params: item_id（必須。無ければ 400、存在しなければ 404）/ quantity（任意、> 0）
  # 同じ品目の未購入は 1 件（モデルの検証 + DB の部分一意インデックス）なので、
  # 既にあれば作らずに「すでにある」と通知する（冪等）。在庫（Stock）には触れない。
  # 戻り先は操作元（同一ホストの Referer）、分からなければ買い物リスト画面。
  def create
    item = Item.find(params.require(:item_id))
    ShoppingListItem.create!(item:, quantity: params[:quantity].presence)
    redirect_back_to_origin notice: "#{item.name}を買い物リストに追加しました"
  rescue ActiveRecord::RecordInvalid => e
    if e.record.errors.of_kind?(:item_id, :taken)
      redirect_back_to_origin notice: already_listed_message(item)
    else
      redirect_back_to_origin alert: "#{item.name}を買い物リストに追加できませんでした（数量を確認してください）"
    end
  rescue ActiveRecord::RecordNotUnique
    # モデルの検証を通過した後の競合（DB の部分一意インデックス違反）
    redirect_back_to_origin notice: already_listed_message(item)
  end

  private

  def redirect_back_to_origin(flash_messages)
    redirect_back_or_to shopping_list_items_path, status: :see_other, **flash_messages
  end

  def already_listed_message(item)
    "#{item.name}はすでに買い物リストにあります"
  end

  # item と在庫（在庫合計・少なめ判定に使う）を事前読み込みし、項目数に依らずクエリ数を一定にする
  def present(scope)
    scope.includes(item: :stocks).map { |entry| ShoppingListItemPresenter.new(entry) }
  end
end
