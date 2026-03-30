# frozen_string_literal: true

require "openssl"
require "securerandom"

module EUDI
  # Emisor de credenciales verificables (SD-JWT VC / JWT con claims W3C VC).
  class Issuer
    SIGNING_CURVE = "prime256v1"

    attr_reader :issuer_id, :private_key, :public_key

    # +issuer_id+ se usa como claim +iss+ (URI HTTPS del emisor, p. ej. "https://pid.example.gov").
    # +private_key+ opcional (OpenSSL::PKey::EC): importación; si no, se genera par nuevo.
    def initialize(issuer_id:, private_key: nil)
      @issuer_id = issuer_id.to_s.freeze
      setup_signing_keys!(private_key)
    end

    # Emite una +Credential+ firmada en ES256 (JWT con +vc+ W3C).
    #
    # +types+ — tipos de credencial además de VerifiableCredential (se añade si falta).
    # +credential_subject+ — Hash (claims del titular / atributos).
    # Opciones: +:exp+ (unix), +:jti+, +:kid+ (JWT header), +:format+ (por defecto dc+sd-jwt).
    def issue_credential(types:, credential_subject:, **opts)
      list = Array(types).map(&:to_s)
      list.unshift("VerifiableCredential") unless list.include?("VerifiableCredential")

      vc = {
        "type" => list.uniq,
        "credentialSubject" => stringify_keys(credential_subject)
      }

      now = Time.now.to_i
      payload = {
        "iss" => @issuer_id,
        "iat" => now,
        "jti" => (opts[:jti] || SecureRandom.uuid).to_s,
        "vc" => vc
      }
      payload["exp"] = opts[:exp].to_i if opts.key?(:exp) && opts[:exp]

      header = { "typ" => "JWT" }
      header["kid"] = opts[:kid].to_s if opts[:kid]

      sd_jwt_raw = JwtUtil.encode_jwt_es256(payload, @private_key, header: header)

      Credential.new(sd_jwt_raw: sd_jwt_raw, format: (opts[:format] || "dc+sd-jwt"))
    end

    def verify_issued_token(jwt_string)
      JwtUtil.verify_jwt_es256(jwt_string, @public_key, expected_iss: @issuer_id)
    end

    private

    def setup_signing_keys!(existing)
      if existing
        raise ArgumentError, "private_key debe ser OpenSSL::PKey::EC" unless existing.is_a?(OpenSSL::PKey::EC)

        @private_key = existing
      else
        @private_key = OpenSSL::PKey::EC.generate(SIGNING_CURVE)
      end

      @public_key = OpenSSL::PKey::EC.new(@private_key.public_to_pem)
    end

    def stringify_keys(h)
      case h
      when Hash
        h.transform_keys { |k| k.to_s }.transform_values { |v| stringify_keys(v) }
      when Array
        h.map { |e| stringify_keys(e) }
      else
        h
      end
    end
  end
end
