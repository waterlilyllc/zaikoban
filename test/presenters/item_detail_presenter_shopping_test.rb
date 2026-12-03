require "test_helper"

# TICKET-017: アイテム詳細の「買い物リストに追加済み」状態
class ItemDetailPresenterShoppingTest < ActiveSupport::TestCase
  fixtures :items

  test "既定では買い物リストに入っていない" do
    assert_not ItemDetailPresenter.new(items(:milk)).in_shopping_list?
  end

  test "コントローラが渡した判定結果をそのまま返す（DB に問い合わせない）" do
    presenter = ItemDetailPresenter.new(items(:milk), in_shopping_list: true)
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }

    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      assert presenter.in_shopping_list?
    end
    assert_empty queries
  end
end
