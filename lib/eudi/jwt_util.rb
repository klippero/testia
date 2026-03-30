# frozen_string_literal: true

require "base64"
require "json"
require "openssl"

module EUDI
  # JWT ES256 (JWS compact) sin dependencias externas: firma ECDSA P-256 + SHA-256.
  module JwtUtil
    module_function

    def decode_payload(jwt)
      parts = jwt.to_s.split(".")
      raise ArgumentError, "JWT inválido" if parts.length < 2

      parse_json_b64url(parts[1])
    end

    def encode_jwt_es256(payload, private_key, header: nil)
      raise ArgumentError, "se esperaba OpenSSL::PKey::EC" unless private_key.is_a?(OpenSSL::PKey::EC)

      h = header || { "alg" => "ES256", "typ" => "JWT" }
      h = h.merge("alg" => "ES256") # forzar ES256
      header_b64 = json_b64url(h)
      payload_b64 = json_b64url(payload)
      signing_input = "#{header_b64}.#{payload_b64}"
      der = private_key.sign(OpenSSL::Digest::SHA256.new, signing_input)
      raw = es256_der_to_raw(der)
      sig_b64 = base64url_encode(raw)

      "#{header_b64}.#{payload_b64}.#{sig_b64}"
    end

    def verify_jwt_es256(jwt_string, public_key, expected_iss: nil)
      raise ArgumentError, "se esperaba OpenSSL::PKey::EC" unless public_key.is_a?(OpenSSL::PKey::EC)

      parts = jwt_string.to_s.split(".")
      raise ArgumentError, "JWT inválido" unless parts.length == 3

      header = parse_json_b64url(parts[0])
      raise ArgumentError, "alg debe ser ES256" unless header["alg"] == "ES256"

      signing_input = "#{parts[0]}.#{parts[1]}"
      raw = base64url_decode(parts[2])
      der = es256_raw_to_der(raw)
      ok = public_key.verify(OpenSSL::Digest::SHA256.new, der, signing_input)
      raise ArgumentError, "firma inválida" unless ok

      payload = parse_json_b64url(parts[1])
      if expected_iss && payload["iss"] != expected_iss
        raise ArgumentError, "iss no coincide"
      end

      payload
    end

    def json_b64url(obj)
      base64url_encode(JSON.generate(obj))
    end

    def base64url_encode(bin)
      Base64.urlsafe_encode64(bin.to_s.b, padding: false)
    end

    def base64url_decode(str)
      s = str.to_s.tr("-", "+").tr("_", "/")
      padding = (4 - s.length % 4) % 4
      Base64.decode64(s + ("=" * padding))
    end

    def parse_json_b64url(b64)
      padding = (4 - b64.length % 4) % 4
      json = Base64.urlsafe_decode64(b64 + ("=" * padding))
      JSON.parse(json)
    end

    # ASN.1 ECDSA (DER) → IEEE P1363 R||S (64 octetos para P-256)
    def es256_der_to_raw(der)
      seq = OpenSSL::ASN1.decode(der)
      r = seq.value[0].value.to_i
      s = seq.value[1].value.to_i
      int_to_fixed_octets(r, 32) + int_to_fixed_octets(s, 32)
    end

    def es256_raw_to_der(raw)
      raise ArgumentError, "firma ES256 debe ser 64 octetos" unless raw.bytesize == 64

      r = OpenSSL::BN.new(raw[0, 32].unpack1("H*"), 16)
      s = OpenSSL::BN.new(raw[32, 32].unpack1("H*"), 16)
      OpenSSL::ASN1::Sequence.new([
        OpenSSL::ASN1::Integer.new(r),
        OpenSSL::ASN1::Integer.new(s)
      ]).to_der
    end

    def int_to_fixed_octets(n, len)
      hex = n.to_s(16)
      hex = hex.length.odd? ? "0#{hex}" : hex
      bin = [hex].pack("H*")
      bin = bin[-len..] if bin.bytesize > len
      bin.rjust(len, "\0")
    end
  end
end
