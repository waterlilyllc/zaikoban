require "test_helper"

# flash → レイアウトのトースト表示までの流れを、テスト専用のルート・コントローラで検証する
# （本番のルート・コントローラは追加しない。TICKET-010 / 017 は同じ要領で flash を設定する）。
class ToastFlowTest < ActionDispatch::IntegrationTest
  class ToastTestController < ApplicationController
    def create
      redirect_to "/toast_test", notice: "牛乳を 1 本使いました"
    end

    def show
      render inline: "<main>画面</main>", layout: "application"
    end

    def invalid
      flash.now[:alert] = "数量が在庫を超えています"
      render inline: "<main>画面</main>", layout: "application", status: :unprocessable_entity
    end
  end

  # Rails 7.1 の IntegrationTest では with_routing がアプリのルートに反映されないため、
  # 既存ルートを残したままテスト用ルートを一時的に追加し、終了後に再読み込みして元に戻す。
  def with_toast_routes
    routes = Rails.application.routes
    routes.disable_clear_and_finalize = true
    routes.draw do
      post "/toast_test", to: "toast_flow_test/toast_test#create"
      get "/toast_test", to: "toast_flow_test/toast_test#show"
      post "/toast_test/invalid", to: "toast_flow_test/toast_test#invalid"
    end
    yield
  ensure
    routes.disable_clear_and_finalize = false
    Rails.application.reload_routes!
  end

  test "notice 付きでリダイレクトすると遷移先でトーストが表示され、次のリクエストでは消える" do
    with_toast_routes do
      post "/toast_test"
      follow_redirect!

      assert_response :success
      assert_select "#toast-region [data-toast][data-toast-type=notice][role=status]", text: /牛乳を 1 本使いました/

      get "/toast_test"
      assert_select "#toast-region [data-toast]", 0
    end
  end

  test "flash.now の alert は同一リクエストでトーストとして表示される" do
    with_toast_routes do
      post "/toast_test/invalid"

      assert_response :unprocessable_entity
      assert_select "#toast-region [data-toast][data-toast-type=alert][role=alert]", text: /数量が在庫を超えています/
    end
  end

  test "既存画面（ホーム）にもトーストのコンテナが描画される" do
    get "/"
    assert_select "body > #toast-region", 1
  end
end
