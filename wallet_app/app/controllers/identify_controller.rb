# frozen_string_literal: true

class IdentifyController < ApplicationController
  layout false

  def show
    @holder_sub = current_holder_sub
  end

  def create
    sub = params.require(:holder_sub).to_s.strip
    if sub.blank?
      redirect_to identify_path, alert: "El identificador no puede estar vacío (p. ej. un did:web o un UUID de titular)."
      return
    end

    session[:eudi_holder_sub] = sub
    redirect_to wallet_path, notice: "Cartera iniciada para este titular."
  end

  def destroy
    sub = current_holder_sub
    session.delete(:eudi_holder_sub)
    if sub.present?
      mutex = Rails.application.config.x.eudi_wallets_mutex
      store = Rails.application.config.x.eudi_wallets
      mutex.synchronize { store.delete(sub) }
    end
    redirect_to identify_path, notice: "Sesión cerrada. Indica un identificador para continuar."
  end
end
