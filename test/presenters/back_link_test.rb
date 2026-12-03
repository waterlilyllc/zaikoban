require "test_helper"

# TICKET-014: 戻るリンクの戻り先とラベル
class BackLinkTest < ActiveSupport::TestCase
  BASE = "http://www.example.com".freeze
  FROM = %w[home#index stocks#index shopping_list_items#index].freeze

  def resolve(return_to: nil, referer: nil, allowed: FROM, default: "/stocks", current_path: "/items/1")
    BackLink.resolve(default:, allowed:, return_to:, referer:, base_url: BASE, current_path:)
  end

  def assert_default(link)
    assert_equal BackLink.new(path: "/stocks", label: "備蓄一覧へ戻る"), link
  end

  # --- 採用 ----------------------------------------------------------------

  test "同一ホストの Referer が許可した画面なら、その画面へ戻る" do
    assert_equal BackLink.new(path: "/", label: "ホームへ戻る"), resolve(referer: "#{BASE}/")
    assert_equal BackLink.new(path: "/shopping_list", label: "買い物リストへ戻る"), resolve(referer: "#{BASE}/shopping_list")
  end

  test "一覧の検索・絞り込みの条件を保ち、フラグメントは捨てる" do
    link = resolve(referer: "#{BASE}/stocks?q=%E7%89%9B&filter=expiring#top")

    assert_equal "/stocks?q=%E7%89%9B&filter=expiring", link.path
    assert_equal "備蓄一覧へ戻る", link.label
  end

  test "return_to は Referer より優先する" do
    assert_equal "/shopping_list", resolve(return_to: "/shopping_list", referer: "#{BASE}/").path
  end

  test "return_to が不正なら Referer を使う" do
    assert_equal "/", resolve(return_to: "//evil.example", referer: "#{BASE}/").path
  end

  test "品目の詳細へのラベル" do
    link = resolve(referer: "#{BASE}/items/5", allowed: %w[items#show], current_path: "/stocks/new")

    assert_equal BackLink.new(path: "/items/5", label: "品目の詳細へ戻る"), link
  end

  test "候補が無ければ既定の戻り先とそのラベル" do
    assert_default resolve
    assert_equal BackLink.new(path: "/", label: "ホームへ戻る"), resolve(default: "/", allowed: [])
  end

  # --- 拒否 ----------------------------------------------------------------

  {
    "他のホスト" => "https://evil.example/stocks",
    "同じホスト名で別のポート" => "http://www.example.com:8080/",
    "同じホストで別のスキーム" => "https://www.example.com/",
    "解釈できない URL" => "http://www.example.com/%%",
    "javascript: スキーム" => "javascript:alert(1)",
    "ルートに無いパス" => "#{BASE}/no-such-page",
    "許可していない画面" => "#{BASE}/stocks/new",
    "GET で開けない画面" => "#{BASE}/stocks/1/consumption",
    "表示中の画面そのもの" => "#{BASE}/items/1",
    "長すぎる値" => "#{BASE}/stocks?q=#{'a' * BackLink::MAX_LENGTH}"
  }.each do |label, referer|
    test "Referer が#{label}なら既定へ戻る" do
      assert_default resolve(referer:)
    end
  end

  {
    "プロトコル相対" => "//evil.example/",
    "バックスラッシュ" => "/\\evil.example/",
    "絶対 URL" => "http://www.example.com/",
    "javascript: スキーム" => "javascript:alert(1)",
    "相対パス（/ で始まらない）" => "stocks",
    "改行を含む" => "/\nstocks",
    "ルートに無いパス" => "/no-such-page",
    "許可していない画面" => "/stocks/new"
  }.each do |label, return_to|
    test "return_to が#{label}なら既定へ戻る" do
      assert_default resolve(return_to:)
    end
  end

  test "return_to が文字列でなければ無視する" do
    assert_default resolve(return_to: ["/"])
    assert_default resolve(return_to: { "a" => "/" })
  end
end
