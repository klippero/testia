# frozen_string_literal: true

require "securerandom"

module EUDI
  # Stored verifiable credential in the wallet (holder-side).
  # +format+ follows IANA / OpenID4VP, e.g. "dc+sd-jwt" for SD-JWT VC.
  class Credential
    SUPPORTED_FORMATS = %w[dc+sd-jwt vc+sd-jwt jwt_vc_json].freeze

    attr_reader :id, :format, :sd_jwt_raw, :created_at

    def initialize(sd_jwt_raw:, id: nil, format: "dc+sd-jwt")
      @sd_jwt_raw = sd_jwt_raw.to_s.freeze
      @format = format.to_s.freeze
      @id = (id || SecureRandom.uuid).freeze
      @created_at = Time.now.utc.freeze
      validate!
    end

    def sd_jwt
      @sd_jwt ||= SdJwtVc.parse(@sd_jwt_raw)
    end

    def credential_types
      sd_jwt.credential_types
    end

    def issuer
      sd_jwt.issuer
    end

    def jti
      sd_jwt.jti
    end

    # Fila de UI: no lanza si el token almacenado es ilegible.
    def wallet_ui_summary
      {
        id: id,
        issuer: issuer,
        types: credential_types,
        format: format,
        parse_error: nil
      }
    rescue ArgumentError, JSON::ParserError
      {
        id: id,
        issuer: nil,
        types: [],
        format: format,
        parse_error: "Este token no se puede decodificar. Sustitúyelo por un SD-JWT válido."
      }
    end

    private

    def validate!
      unless SUPPORTED_FORMATS.include?(@format)
        raise ArgumentError, "Formato no soportado: #{@format}"
      end

      return unless @sd_jwt_raw.empty?

      raise ArgumentError, "sd_jwt_raw no puede estar vacío"
    end
  end
end
