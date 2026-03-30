# frozen_string_literal: true

require_relative "boot"

require "rails/all"

Bundler.require(*Rails.groups)

module EudiWalletApp
  class Application < Rails::Application
    config.load_defaults 8.1

    parent_lib = Rails.root.join("../lib")
    config.autoload_paths << parent_lib
    config.eager_load_paths << parent_lib

    # app/services no está en autoload por defecto en todas las configuraciones
    services = Rails.root.join("app/services")
    config.autoload_paths << services
    config.eager_load_paths << services

    config.api_only = false

    config.middleware.use ActionDispatch::Cookies
    config.middleware.use ActionDispatch::Session::CookieStore,
      key: "_eudi_wallet_session",
      same_site: :lax,
      secure: Rails.env.production?
    config.middleware.use ActionDispatch::Flash

    # Cartera: sin credentials cifrados en repo; en producción define SECRET_KEY_BASE.
    config.secret_key_base = ENV.fetch(
      "SECRET_KEY_BASE",
      "eudi_wallet_development_secret_key_base_min_32_chars_ok"
    )
  end
end
