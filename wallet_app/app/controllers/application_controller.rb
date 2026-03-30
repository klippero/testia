# frozen_string_literal: true

class ApplicationController < ActionController::Base
  helper_method :current_holder_sub, :issuer_app_url

  private

  def current_holder_sub
    session[:eudi_holder_sub].to_s.strip.presence
  end

  def current_wallet
    sub = current_holder_sub
    return nil if sub.blank?

    mutex = Rails.application.config.x.eudi_wallets_mutex
    store = Rails.application.config.x.eudi_wallets
    mutex.synchronize do
      store[sub] ||= EUDI::Wallet.new(holder_sub: sub)
    end
  end

  def require_holder!
    return if current_holder_sub.present?

    redirect_to identify_path, alert: "Indica primero tu identificador de titular."
  end

  def issuer_app_url
    ENV.fetch("EUDI_ISSUER_APP_URL", "http://localhost:3000")
  end
end
