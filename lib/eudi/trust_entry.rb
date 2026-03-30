# frozen_string_literal: true

require "openssl"

module EUDI
  # Entrada en el registro de confianza (emisor reconocido).
  class TrustEntry
    attr_reader :issuer_id, :public_key, :metadata, :allowed_credential_types

    def initialize(issuer_id:, public_key: nil, metadata: {}, allowed_credential_types: nil)
      @issuer_id = IssuerId.normalize(issuer_id)
      @public_key = public_key
      @metadata = metadata.transform_keys(&:to_s).freeze
      @allowed_credential_types = allowed_credential_types&.map(&:to_s)&.freeze
    end

    def allows_credential_types?(types)
      return true if @allowed_credential_types.nil?

      t = Array(types).map(&:to_s)
      !(t & @allowed_credential_types).empty?
    end

    def has_verification_key?
      @public_key.is_a?(OpenSSL::PKey::EC)
    end
  end
end
