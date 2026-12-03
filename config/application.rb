require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
require "action_mailbox/engine"
require "action_text/engine"
require "action_view/railtie"
require "action_cable/engine"
# require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module App
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 7.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w(assets tasks))

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # 表示・日付判定（期限の「残り N 日」、Date.current など）は日本時間で行う。
    # DB への保存は UTC のまま（active_record.default_timezone は既定の :utc）。
    config.time_zone = "Tokyo"

    # 画面・エラーメッセージは日本語（config/locales/ja.yml）。追加の gem は使わない。
    config.i18n.default_locale = :ja
    config.i18n.available_locales = %i[ja en]
    # モデルごとに full_message の書式を変えられるようにする（StockRegistration は完結した文を持つため "%{message}"）
    config.active_model.i18n_customize_full_message = true
    # config.eager_load_paths << Rails.root.join("extras")

    # Don't generate system test files.
    config.generators.system_tests = nil
  end
end
