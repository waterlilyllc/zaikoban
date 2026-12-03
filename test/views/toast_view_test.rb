require "test_helper"

class ToastViewTest < ActionView::TestCase
  # --- 単体トースト（shared/_toast） ---------------------------------------

  test "成功トーストは role=status・aria-live=polite で 4 秒後に自動非表示" do
    render "shared/toast", type: :notice, message: "保存しました"

    assert_select "[data-toast][data-toast-type=notice][data-testid=toast]", 1 do |toast|
      assert_equal "status", toast.first["role"]
      assert_equal "polite", toast.first["aria-live"]
      assert_equal "true", toast.first["aria-atomic"]
      assert_equal "4000", toast.first["data-toast-timeout"]
    end
    assert_select "[data-toast]", text: /保存しました/
    assert_select "[data-toast] .material-symbols-outlined[aria-hidden=true]", text: "check_circle"
  end

  test "エラートーストは role=alert で自動非表示しない" do
    render "shared/toast", type: :alert, message: "保存できませんでした"

    assert_select "[data-toast][data-toast-type=alert]", 1 do |toast|
      assert_equal "alert", toast.first["role"]
      assert_nil toast.first["aria-live"]
      assert_nil toast.first["data-toast-timeout"]
    end
    assert_select "[data-toast] .material-symbols-outlined[aria-hidden=true]", text: "error"
  end

  test "成功とエラーで配色が異なる" do
    notice_html = render("shared/toast", type: :notice, message: "a")
    alert_html = render("shared/toast", type: :alert, message: "b")

    assert_includes notice_html, "bg-inverse-surface"
    assert_includes alert_html, "bg-error-container"
  end

  test "閉じるボタンは type=button とアクセシブルな名前を持ち、アイコンは隠す" do
    render "shared/toast", type: :notice, message: "保存しました"

    assert_select "[data-toast] button[type=button][data-toast-close][aria-label=通知を閉じる]", 1
    assert_select "[data-toast] button[data-toast-close] .material-symbols-outlined[aria-hidden=true]", text: "close"
  end

  test "メッセージは HTML エスケープされる" do
    html = render("shared/toast", type: :alert, message: "<script>alert(1)</script>")

    assert_includes html, "&lt;script&gt;alert(1)&lt;/script&gt;"
    assert_select "[data-toast] script", 0
  end

  test "アニメーションは motion-safe のみで行い、reduced-motion では行わない" do
    html = render("shared/toast", type: :notice, message: "a")

    assert_includes html, "motion-safe:transition"
    assert_includes html, "motion-reduce:transition-none"
  end

  test "未知の種類は ArgumentError" do
    error = assert_raises(ActionView::Template::Error) { render "shared/toast", type: :warning, message: "x" }
    assert_kind_of ArgumentError, error.cause
  end

  # --- コンテナ（shared/_toasts） -------------------------------------------

  test "flash の件数分トーストを描画する" do
    flash[:notice] = %w[1件目 2件目]
    flash[:alert] = "失敗"
    render "shared/toasts"

    assert_select "#toast-region[data-testid=toast-region] [data-toast]", 3
    assert_select "#toast-region [data-toast-type=notice]", 2
    assert_select "#toast-region [data-toast-type=alert]", 1
  end

  test "flash が空でもコンテナは描画し、スクリプトは出力しない" do
    render "shared/toasts"

    assert_select "#toast-region", 1
    assert_select "#toast-region [data-toast]", 0
    assert_select "script", 0
  end

  test "コンテナは画面下部に固定され、下の要素の操作を妨げない" do
    html = render("shared/toasts")

    assert_select "#toast-region.fixed.pointer-events-none.bottom-40", 1
    flash[:notice] = "a"
    assert_includes render("shared/toast", type: :notice, message: "a"), "pointer-events-auto"
    assert_not_nil html
  end

  test "トーストがあるときは自動非表示・閉じる・reduced-motion のスクリプトを出力する" do
    flash[:notice] = "保存しました"
    render "shared/toasts"

    assert_select "script", 1 do |script|
      js = script.first.text
      assert_includes js, "prefers-reduced-motion: reduce"
      assert_includes js, "toastTimeout"
      assert_includes js, "[data-toast-close]"
      assert_includes js, "mouseenter"
      assert_includes js, "focusin"
    end
  end
end
