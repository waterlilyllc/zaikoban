require "test_helper"

class DemoSeedTest < ActiveSupport::TestCase
  TODAY = Date.new(2027, 4, 1)

  # 他テストクラスの fixtures が同じ DB に残っている場合があるため、空の状態から検証する
  # （トランザクショナルテストのため各テスト後にロールバックされる）
  setup do
    [ShoppingListItem, Stock, Box, Location, Item].each(&:delete_all)
  end

  # --- 実行環境ガード -------------------------------------------------------

  test "production で許可が無ければ例外となり DB を変更しない" do
    error = assert_raises(DemoSeed::ProductionNotAllowed) do
      run_seed(env: env("production"), allow: nil)
    end
    assert_includes error.message, "ALLOW_DEMO_SEED=1"
    assert_equal 0, Item.count + Location.count
  end

  test "production で許可フラグが 1 以外なら拒否する" do
    %w[true yes 0].each do |value|
      assert_raises(DemoSeed::ProductionNotAllowed, "allow=#{value} は拒否されるべき") do
        run_seed(env: env("production"), allow: value)
      end
    end
  end

  test "production でも ALLOW_DEMO_SEED=1 なら実行する" do
    run_seed(env: env("production"), allow: "1")
    assert_operator Item.count, :>, 0
  end

  test "development / test では許可なしで実行する" do
    run_seed(env: env("development"), allow: nil)
    assert_operator Item.count, :>, 0
    run_seed(env: env("test"), allow: nil)
    assert_operator Item.count, :>, 0
  end

  test "既定では ENV の ALLOW_DEMO_SEED を参照する" do
    assert_equal "ALLOW_DEMO_SEED", DemoSeed::ALLOW_ENV
  end

  # --- 場所・箱 -------------------------------------------------------------

  test "家庭の収納場所 4 件をアイコン付きで作成する" do
    run_seed
    assert_equal %w[冷蔵庫 パントリー 洗面所 押し入れ].sort, Location.pluck(:name).sort
    assert_equal "kitchen", Location.find_by!(name: "冷蔵庫").icon
    assert Location.all.all? { |l| l.icon.present? }, "全場所にアイコンを設定する"
  end

  test "場所に属する箱 4 件を作成する" do
    run_seed
    boxes = Box.includes(:location).map { |b| [b.location.name, b.name] }
    assert_equal [
      %w[パントリー 食品ストック箱],
      %w[パントリー 飲料ケース],
      %w[洗面所 洗剤ストック],
      %w[押し入れ 防災ボックス]
    ].sort, boxes.sort
  end

  # --- アイテム・在庫 -------------------------------------------------------

  test "アイテム 12 件・在庫 13 件を作成する" do
    run_seed
    assert_equal 12, Item.count
    assert_equal 13, Stock.count
  end

  test "日本語の現実的な品目名を含む" do
    run_seed
    names = Item.pluck(:name)
    %w[牛乳 お米 トイレットペーパー 保存水\ 2L].each { |name| assert_includes names, name }
  end

  test "FIX UI のカテゴリチップ（食品・日用品・飲料・防災）をすべて網羅する" do
    run_seed
    assert_empty %w[food daily drink disaster] - Item.distinct.pluck(:category)
  end

  test "FIX UI のサンプルカード（牛乳・冷蔵庫・1/4 残り・残り2日）を再現する" do
    run_seed
    stock = Item.find_by!(name: "牛乳").stocks.sole
    assert_equal "冷蔵庫", stock.location.name
    assert_equal BigDecimal("0.25"), stock.quantity
    assert_equal TODAY + 2, stock.expires_on
  end

  test "複数の場所に在庫を持つアイテム（内訳が複数行）を含む" do
    run_seed
    multi = Item.joins(:stocks).group(:id).having("COUNT(DISTINCT stocks.location_id) > 1").count
    assert_operator multi.size, :>=, 1
    water = Item.find_by!(name: "保存水 2L")
    assert_equal %w[パントリー 押し入れ], water.stocks.map { |s| s.location.name }.sort
  end

  test "箱に入った在庫と箱を指定しない在庫の両方を含み、箱の場所と整合する" do
    run_seed
    assert Stock.where.not(box_id: nil).exists?
    assert Stock.where(box_id: nil).exists?
    Stock.where.not(box_id: nil).includes(:box).each do |stock|
      assert_equal stock.box.location_id, stock.location_id
    end
  end

  test "期限は実行日からの相対日数で決まる" do
    run_seed(today: Date.new(2030, 1, 1))
    assert_equal Date.new(2030, 1, 3), Item.find_by!(name: "牛乳").earliest_expires_on
    assert_equal Date.new(2029, 12, 31), Item.find_by!(name: "ヨーグルト").earliest_expires_on
  end

  test "実行日を省略すると Date.current を基準にする" do
    DemoSeed.call(env: env("development"), allow: nil)
    assert_equal Date.current + 2, Item.find_by!(name: "牛乳").earliest_expires_on
  end

  # --- 買い物リスト ---------------------------------------------------------

  test "買い物リスト項目 4 件（未購入 3・購入済み 1）を作成する" do
    run_seed
    assert_equal 4, ShoppingListItem.count
    assert_equal %w[キッチンペーパー トイレットペーパー 牛乳].sort, ShoppingListItem.unpurchased.pluck(:name).sort
    assert_equal %w[卵], ShoppingListItem.purchased.pluck(:name)
  end

  test "購入済み項目の購入日時は実行日の前日" do
    run_seed
    assert_equal TODAY - 1, ShoppingListItem.purchased.sole.purchased_at.to_date
  end

  test "Item に紐づく項目と紐づかない項目の両方を含む" do
    run_seed
    assert ShoppingListItem.where.not(item_id: nil).exists?
    assert_nil ShoppingListItem.find_by!(name: "キッチンペーパー").item
    assert_equal Item.find_by!(name: "トイレットペーパー"), ShoppingListItem.find_by!(name: "トイレットペーパー").item
  end

  test "在庫少なめのアイテムが未購入の買い物項目に含まれる" do
    run_seed
    low_stock_in_list = ShoppingListItem.unpurchased.includes(:item).filter_map(&:item).select(&:low_stock?)
    assert_operator low_stock_in_list.size, :>=, 1
  end

  # --- 期限・数量のバリエーション -------------------------------------------

  test "期限のバリエーション 5 種（期限切れ / 3 日以内 / 4〜7 日 / 30 日超 / なし）を含む" do
    run_seed
    assert Stock.where(expires_on: ...TODAY).exists?, "期限切れ"
    assert Stock.where(expires_on: TODAY..(TODAY + 3)).exists?, "3 日以内"
    assert Stock.where(expires_on: (TODAY + 4)..(TODAY + 7)).exists?, "4〜7 日"
    assert Stock.where(expires_on: (TODAY + 31)..).exists?, "30 日超"
    assert Stock.where(expires_on: nil).exists?, "期限なし"
  end

  test "数量 0 と端数の在庫を含む" do
    run_seed
    assert Stock.where(quantity: 0).exists?, "数量 0"
    assert Stock.pluck(:quantity).any? { |q| q != q.truncate }, "端数"
  end

  test "在庫少なめと十分なアイテムの両方を含む" do
    run_seed
    low, enough = Item.includes(:stocks).partition(&:low_stock?)
    assert_includes low.map(&:name), "牛乳"               # 0.25 <= しきい値 1
    assert_includes low.map(&:name), "トイレットペーパー" # 在庫 0
    assert_includes low.map(&:name), "サバ缶"             # 2 <= しきい値 3
    assert_includes enough.map(&:name), "お米"
    assert_operator enough.size, :>=, 1
  end

  test "しきい値を設定したアイテムと設定しないアイテムの両方を含む" do
    run_seed
    assert Item.where(low_stock_threshold: nil).exists?
    assert Item.where.not(low_stock_threshold: nil).exists?
  end

  # --- 冪等性・結果 ---------------------------------------------------------

  test "同じ日に 2 回実行しても件数と属性が変わらない" do
    run_seed
    first = snapshot
    run_seed
    assert_equal first, snapshot
  end

  test "手動で変更した値は再実行で seed 定義の値に戻る" do
    run_seed
    milk = Item.find_by!(name: "牛乳")
    milk.stocks.sole.update!(quantity: 9, expires_on: TODAY + 100)
    milk.update!(low_stock_threshold: 5)
    ShoppingListItem.find_by!(name: "牛乳").mark_purchased!
    ShoppingListItem.find_by!(name: "卵").mark_unpurchased!

    run_seed

    milk.reload
    assert_equal BigDecimal("0.25"), milk.stocks.sole.quantity
    assert_equal TODAY + 2, milk.stocks.sole.expires_on
    assert_equal 1, milk.low_stock_threshold
    assert_not ShoppingListItem.find_by!(name: "牛乳").purchased?
    assert ShoppingListItem.find_by!(name: "卵").purchased?
  end

  test "日付を変えて再実行すると期限が新しい実行日基準に更新される（件数は増えない）" do
    run_seed
    run_seed(today: TODAY + 10)
    assert_equal 13, Stock.count
    assert_equal TODAY + 12, Item.find_by!(name: "牛乳").earliest_expires_on
  end

  test "seed 定義に無い既存レコードは削除・変更しない" do
    own_location = Location.create!(name: "車のトランク", icon: "directions_car")
    own_item = Item.create!(name: "非常食セット", category: :disaster)
    own_stock = Stock.create!(item: own_item, location: own_location, quantity: 3)

    run_seed

    assert_equal "directions_car", own_location.reload.icon
    assert_equal "disaster", own_item.reload.category
    assert_equal BigDecimal("3"), own_stock.reload.quantity
  end

  test "途中で失敗した場合は部分的なデータを残さない" do
    failing = Class.new(DemoSeed) do
      private

      def upsert_shopping_list_item(*)
        raise ActiveRecord::RecordInvalid, ShoppingListItem.new
      end
    end

    assert_raises(ActiveRecord::RecordInvalid) do
      failing.call(today: TODAY, env: env("development"), allow: nil)
    end
    assert_equal 0, Location.count + Box.count + Item.count + Stock.count + ShoppingListItem.count
  end

  test "投入後の件数を結果として返し、サマリ文字列を持つ" do
    result = run_seed
    assert_equal({ locations: 4, boxes: 4, items: 12, stocks: 13, shopping_list_items: 4 }, result.to_h)
    assert_equal "場所 4 / 箱 4 / アイテム 12 / 在庫 13 / 買い物リスト 4", result.summary
  end

  # --- db/seeds.rb ----------------------------------------------------------

  test "db/seeds.rb を読み込むと DemoSeed でデータを投入しサマリを表示する" do
    out, = capture_io { load Rails.root.join("db/seeds.rb").to_s }
    assert_equal 12, Item.count
    assert_includes out, "場所 4 / 箱 4 / アイテム 12 / 在庫 13 / 買い物リスト 4"
  end

  private

  def snapshot
    [Location, Box, Item, Stock, ShoppingListItem].to_h do |model|
      [model.name, model.order(:id).map { |r| r.attributes.except("created_at", "updated_at") }]
    end
  end

  def run_seed(today: TODAY, env: self.env("development"), allow: nil)
    DemoSeed.call(today: today, env: env, allow: allow)
  end

  def env(name)
    ActiveSupport::EnvironmentInquirer.new(name)
  end
end
