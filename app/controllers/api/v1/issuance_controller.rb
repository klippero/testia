# frozen_string_literal: true

class Api::V1::IssuanceController < Api::V1::BaseController
  # POST /api/v1/issuance/deliver
  # Emisor (config) genera SD-JWT y registra el emisor en el trust registry.
  # Lo invoca la cartera titular (wallet_app) vía HTTP; también se puede llamar con curl u otras herramientas.
  #
  # JSON: {
  #   "types": ["PersonIdentificationData"],
  #   "credential_subject": { "given_name": "..." },
  #   "allowed_credential_types": ["..."] (opcional),
  #   "registry_metadata": { } (opcional),
  #   "use_config_issuer": true (opcional, default true) — si false, requiere issuer_id y crea emisor efímero
  # }
  def deliver
    types = Array.wrap(params.require(:types))
    subject = params.require(:credential_subject).permit!.to_h
    meta = registry_metadata_from_params
    allowed = params[:allowed_credential_types]
    allowed = Array.wrap(allowed) if allowed

    issuer =
      if ActiveModel::Type::Boolean.new.cast(params.fetch(:use_config_issuer, true))
        Rails.application.config.x.eudi.issuer
      else
        EUDI::Issuer.new(issuer_id: params.require(:issuer_id))
      end

    tsl = Rails.application.config.x.eudi.token_status_list

    cred = EUDI::CredentialIssuance.deliver!(
      issuer: issuer,
      trust_registry: Rails.application.config.x.eudi.trust_registry,
      wallet: nil,
      types: types,
      credential_subject: subject,
      allowed_credential_types: allowed,
      metadata: meta,
      token_status_list: tsl
    )

    render json: {
      sd_jwt: cred.sd_jwt_raw,
      credential_id: cred.id,
      jti: cred.jti,
      issuer: cred.issuer,
      credential_types: cred.credential_types,
      trust_registry_issuer: issuer.issuer_id,
      tsl: {
        head_hash: tsl.head_hash,
        chain_verified: tsl.verify_chain!
      }
    }
  rescue ActionController::ParameterMissing => e
    render json: { error: e.message }, status: :unprocessable_entity
  rescue ArgumentError => e
    render json: { error: e.message }, status: :unprocessable_entity
  rescue EUDI::TokenStatusList::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  private

  def registry_metadata_from_params
    m = params[:registry_metadata]
    return {} if m.blank?

    m.is_a?(ActionController::Parameters) ? m.permit!.to_h : m.to_h.stringify_keys
  end
end
