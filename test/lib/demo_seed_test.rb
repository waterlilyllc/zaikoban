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

  private

  def run_seed(today: TODAY, env: self.env("development"), allow: nil)
    DemoSeed.call(today: today, env: env, allow: allow)
  end

  def env(name)
    ActiveSupport::EnvironmentInquirer.new(name)
  end
end
