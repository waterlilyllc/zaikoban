require "test_helper"

class ToastHelperTest < ActionView::TestCase
  def pairs(messages)
    messages.map { |m| [m.type, m.message] }
  end

  test "toast_messages は flash の notice と alert をトーストにする" do
    flash[:notice] = "保存しました"
    flash[:alert] = "保存できませんでした"
    assert_equal [[:notice, "保存しました"], [:alert, "保存できませんでした"]], pairs(toast_messages)
  end

  test "toast_messages は notice → alert の順に並べる" do
    assert_equal [[:notice, "成功"], [:alert, "失敗"]],
                 pairs(toast_messages({ alert: "失敗", notice: "成功" }))
  end

  test "toast_messages は配列のメッセージを 1 件ずつ展開する" do
    assert_equal [[:notice, "1 件目"], [:notice, "2 件目"]],
                 pairs(toast_messages({ notice: ["1 件目", "2 件目"] }))
  end

  test "toast_messages は空のメッセージを除外する" do
    assert_empty toast_messages({ notice: "", alert: nil })
    assert_empty toast_messages({ notice: [], alert: [" ", nil] })
    assert_empty toast_messages({})
  end

  test "toast_messages は notice / alert 以外のキーを無視する" do
    assert_equal [[:notice, "ok"]], pairs(toast_messages({ notice: "ok", warning: "x", timedout: true }))
  end

  test "toast_messages は文字列キーの Hash と非文字列値を受け付ける" do
    assert_equal [[:alert, "42"]], pairs(toast_messages({ "alert" => 42 }))
  end

  test "toast_config は成功トーストを status / polite / 4 秒で自動非表示とする" do
    config = toast_config(:notice)
    assert_equal "status", config[:role]
    assert_equal "polite", config[:live]
    assert_equal "check_circle", config[:icon]
    assert_equal 4000, config[:timeout]
  end

  test "toast_config はエラートーストを alert とし自動非表示しない" do
    config = toast_config("alert")
    assert_equal "alert", config[:role]
    assert_nil config[:live]
    assert_equal "error", config[:icon]
    assert_nil config[:timeout]
  end

  test "toast_config は未知の種類で ArgumentError" do
    assert_raises(ArgumentError) { toast_config(:warning) }
  end
end
