# frozen_string_literal: true

class Api::V1::TslController < Api::V1::BaseController
  # GET /api/v1/tsl — manifiesto (cabeza de cadena, número de bloques, verificación).
  # GET /api/v1/tsl?full=1 — incluye todos los bloques del ledger.
  def show
    tsl = token_status_list
    full = ActiveModel::Type::Boolean.new.cast(params[:full])
    render json: tsl.to_h(include_chain: full)
  end

  # GET /api/v1/tsl/status?jti=...
  def status
    jti = params.require(:jti)
    tsl = token_status_list
    rec = tsl.status_for(jti)
    unless rec
      render json: { error: "jti no registrado en TSL", jti: jti }, status: :not_found
      return
    end

    render json: {
      jti: jti,
      issuer_id: rec[:issuer_id],
      status: rec[:status],
      block_index: rec[:block_index],
      at: rec[:at],
      active: tsl.active?(jti)
    }
  end

  # POST /api/v1/tsl/revoke  JSON: { "jti": "...", "reason": "..." opcional }
  def revoke
    jti = params.require(:jti)
    token_status_list.revoke!(jti, reason: params[:reason])
    render json: { ok: true, jti: jti, head_hash: token_status_list.head_hash }
  rescue EUDI::TokenStatusList::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  # POST /api/v1/tsl/suspend
  def suspend
    jti = params.require(:jti)
    token_status_list.suspend!(jti, reason: params[:reason])
    render json: { ok: true, jti: jti, head_hash: token_status_list.head_hash }
  rescue EUDI::TokenStatusList::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  private

  def token_status_list
    Rails.application.config.x.eudi.token_status_list
  end
end
