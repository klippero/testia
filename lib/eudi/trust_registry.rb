# frozen_string_literal: true

module EUDI
  # Registro de confianza: emisores (iss) autorizados y, opcionalmente, su clave pública
  # para validar JWT/SD-JWT y restricciones por tipo de credencial.
  class TrustRegistry
    def initialize
      @entries = {}
    end

    # Registra un emisor. +public_key+ (OpenSSL::PKey::EC) permite verificar firmas ES256.
    # +allowed_credential_types+ — si se indica, la credencial debe incluir al menos uno de esos tipos (p. ej. "PersonIdentificationData").
    def register(issuer_id:, public_key: nil, metadata: {}, allowed_credential_types: nil)
      entry = TrustEntry.new(
        issuer_id: issuer_id,
        public_key: public_key,
        metadata: metadata,
        allowed_credential_types: allowed_credential_types
      )
      @entries[entry.issuer_id] = entry
      entry
    end

    def unregister(issuer_id)
      @entries.delete(IssuerId.normalize(issuer_id))
    end

    def trusted?(issuer_id)
      @entries.key?(IssuerId.normalize(issuer_id))
    end

    def fetch(issuer_id)
      @entries[IssuerId.normalize(issuer_id)]
    end

    alias [] fetch

    def entries
      @entries.values
    end

    def issuer_ids
      @entries.keys
    end

    # Verifica JWT SD-JWT contra el registro: emisor de confianza, firma ES256 y tipos permitidos.
    def verify_credential(credential)
      verify_sd_jwt_raw(credential.sd_jwt_raw)
    end

    def verify_sd_jwt_raw(sd_jwt_string)
      unverified = JwtUtil.decode_payload(sd_jwt_string)
      iss = unverified["iss"]
      raise ArgumentError, "JWT sin iss" if iss.nil? || iss.to_s.empty?

      entry = fetch(IssuerId.normalize(iss))
      raise ArgumentError, "Emisor no fiable: #{iss}" unless entry

      unless entry.has_verification_key?
        raise ArgumentError, "Emisor #{iss} sin clave pública en el registro"
      end

      payload = JwtUtil.verify_jwt_es256(sd_jwt_string, entry.public_key, expected_iss: nil)
      piss = IssuerId.normalize(payload["iss"])
      unless piss == entry.issuer_id
        raise ArgumentError, "iss del token no coincide con el registro"
      end

      types = payload.dig("vc", "type")
      types = [types] if types.is_a?(String)
      unless entry.allows_credential_types?(types || [])
        raise ArgumentError, "Tipo de credencial no permitido para #{iss}"
      end

      { "payload" => payload, "entry" => entry }
    end
  end
end
