# frozen_string_literal: true

require "openssl"

class Api::V1::DemoController < Api::V1::BaseController
  # POST /api/v1/demo/issue — emite SD-JWT y registra el emisor en el trust registry de la app (no guarda en cartera).
  # Flujo con cartera: POST /api/v1/issuance/deliver
  #
  # JSON: { "issuer_id": "https://...", "types": ["PersonIdentificationData"], "credential_subject": { ... } }
  def issue
    issuer = EUDI::Issuer.new(issuer_id: params.require(:issuer_id))
    types = Array.wrap(params.require(:types))
    subject = params.require(:credential_subject).permit!.to_h
    cred = issuer.issue_credential(types: types, credential_subject: subject)

    reg = Rails.application.config.x.eudi.trust_registry
    reg.register(
      issuer_id: issuer.issuer_id,
      public_key: issuer.public_key,
      metadata: { "source" => "api_demo_issue" },
      allowed_credential_types: cred.credential_types.presence
    )

    tsl = Rails.application.config.x.eudi.token_status_list
    tsl.register!(jti: cred.jti, issuer_id: issuer.issuer_id, meta: { "source" => "api_demo_issue" })

    render json: {
      sd_jwt: cred.sd_jwt_raw,
      jti: cred.jti,
      issuer: cred.issuer,
      credential_types: cred.credential_types,
      tsl_head_hash: tsl.head_hash
    }
  rescue ArgumentError => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  # POST /api/v1/demo/verify
  # JSON: { "sd_jwt": "...", "issuer_id": "https://...", "public_key_pem": "-----BEGIN...", "allowed_credential_types": ["..."] opcional }
  def verify
    registry = EUDI::TrustRegistry.new
    registry.register(
      issuer_id: params.require(:issuer_id),
      public_key: OpenSSL::PKey::EC.new(params.require(:public_key_pem)),
      allowed_credential_types: Array.wrap(params[:allowed_credential_types]).presence
    )
    result = registry.verify_sd_jwt_raw(params.require(:sd_jwt))
    if ActiveModel::Type::Boolean.new.cast(params[:check_tsl])
      jti = result["payload"]["jti"].to_s
      tsl = Rails.application.config.x.eudi.token_status_list
      unless jti.present? && tsl.active?(jti)
        raise ArgumentError,
          "TSL: credencial no activa (revocada, suspendida o jti no registrado): #{jti.presence || '(vacío)'}"
      end
    end
    render json: {
      payload: result["payload"],
      trusted_issuer_id: result["entry"].issuer_id
    }
  rescue ArgumentError, OpenSSL::PKey::PKeyError => e
    render json: { error: e.message }, status: :unprocessable_entity
  end
end
