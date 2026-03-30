# frozen_string_literal: true

class WalletController < ApplicationController
  layout false

  before_action :require_holder!

  ADD_CREDENTIAL_INVALID_MSG =
    "No se pudo añadir la credencial: el texto no es un SD-JWT compacto válido (tres partes base64url separadas por puntos: cabecera.payload.firma).".freeze

  def show
    @wallet = current_wallet
  end

  # La cartera solicita emisión al emisor (HTTP) y guarda el SD-JWT recibido.
  def request_issuance
    @wallet = current_wallet
    subject = {
      "given_name" => params[:given_name].to_s.strip.presence || "Titular",
      "family_name" => params[:family_name].to_s.strip.presence || "Wallet",
      "id" => @wallet.holder_sub
    }

    sd_jwt = ::IssuerIssuance.request_deliver(
      base_url: issuer_app_url,
      types: ["PersonIdentificationData"],
      credential_subject: subject,
      registry_metadata: {
        "holder_sub" => @wallet.holder_sub,
        "source" => "wallet_app_request"
      }
    )

    ensure_decodable_sd_jwt!(sd_jwt)
    @wallet.add(sd_jwt_raw: sd_jwt)
    redirect_to wallet_path, notice: "Credencial emitida por el emisor y guardada en la cartera."
  rescue ::IssuerIssuance::Error => e
    redirect_to wallet_path, alert: e.message
  rescue ArgumentError => e
    redirect_to wallet_path, alert: e.message
  rescue JSON::ParserError
    redirect_to wallet_path, alert: ADD_CREDENTIAL_INVALID_MSG
  end

  def create_credential
    @wallet = current_wallet
    raw = params.require(:sd_jwt_raw).to_s.strip

    if raw.blank?
      redirect_to wallet_path, alert: "El campo no puede estar vacío."
      return
    end

    ensure_decodable_sd_jwt!(raw)
    @wallet.add(sd_jwt_raw: raw)
    redirect_to wallet_path, notice: "Credencial añadida."
  rescue ActionController::ParameterMissing
    redirect_to wallet_path, alert: "Indica el JWT de la credencial en el campo de texto."
  rescue ArgumentError => e
    redirect_to wallet_path, alert: add_credential_user_message(e)
  rescue JSON::ParserError
    redirect_to wallet_path, alert: ADD_CREDENTIAL_INVALID_MSG
  end

  private

  def ensure_decodable_sd_jwt!(raw)
    issuer_jwt = raw.split("~", 2).first.to_s
    EUDI::JwtUtil.decode_payload(issuer_jwt)
  end

  def add_credential_user_message(exception)
    msg = exception.message
    return "El campo no puede estar vacío." if msg.include?("vacío")
    return msg if msg.start_with?("Formato no soportado")

    ADD_CREDENTIAL_INVALID_MSG
  end
end
