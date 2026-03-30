# frozen_string_literal: true

require "openssl"
require "set"

module EUDI
  # Holder wallet compatible with EUDI / OpenID4VP presentation flows.
  class Wallet
    # Curva NIST P-256 (ES256 / JWT alg ES256), alineada con JOSE y credenciales SD-JWT.
    SIGNING_CURVE = "prime256v1"

    attr_reader :holder_sub, :private_key, :public_key

    # +private_key+ opcional (OpenSSL::PKey::EC): solo tests o importación; si no, se genera par nuevo.
    def initialize(holder_sub:, private_key: nil)
      @holder_sub = holder_sub.to_s.freeze
      @credentials = {}
      setup_signing_keys!(private_key)
    end

    # Firma ECDSA-SHA256 (ES256). +message+ es String o binario.
    def sign(message)
      @private_key.sign(OpenSSL::Digest::SHA256.new, message.to_s)
    end

    def verify(signature, message)
      @public_key.verify(OpenSSL::Digest::SHA256.new, signature, message.to_s)
    end

    def add(credential)
      c = credential.is_a?(Credential) ? credential : Credential.new(**credential)
      @credentials[c.id] = c
      c
    end

    def remove(credential_id)
      @credentials.delete(credential_id)
    end

    def [](id)
      @credentials[id]
    end

    def credentials
      @credentials.values
    end

    def find_credential_by_types(required_types, exclude_ids: Set.new)
      return nil if required_types.nil? || required_types.empty?

      req = required_types.map(&:to_s).to_set
      @credentials.values.find do |c|
        next if exclude_ids.include?(c.id)

        (c.credential_types.map(&:to_s).to_set & req).any?
      end
    end

    def first_unused_credential(exclude_ids: Set.new)
      @credentials.values.find { |c| !exclude_ids.include?(c.id) }
    end

    # Full OpenID4VP authorization response for a given presentation_definition (JSON hash).
    def authorize(presentation_definition)
      creds = OpenId4Vp.match_credentials(presentation_definition: presentation_definition, wallet: self)
      OpenId4Vp.build_authorization_response(
        presentation_definition: presentation_definition,
        credentials: creds
      )
    end

    private

    def setup_signing_keys!(existing)
      if existing
        raise ArgumentError, "private_key debe ser OpenSSL::PKey::EC" unless existing.is_a?(OpenSSL::PKey::EC)

        @private_key = existing
      else
        @private_key = OpenSSL::PKey::EC.generate(SIGNING_CURVE)
      end

      @public_key = extract_public_only(@private_key)
    end

    def extract_public_only(ec)
      OpenSSL::PKey::EC.new(ec.public_to_pem)
    end
  end
end
