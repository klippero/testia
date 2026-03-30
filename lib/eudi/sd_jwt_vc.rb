# frozen_string_literal: true

require_relative "jwt_util"

module EUDI
  # SD-JWT VC: issuer-signed JWT followed by optional disclosures separated by "~"
  # (see IETF draft-ietf-oauth-selective-disclosure-jwt).
  class SdJwtVc
    attr_reader :issuer_signed_jwt, :disclosure_strings

    def initialize(issuer_signed_jwt:, disclosure_strings: [])
      @issuer_signed_jwt = issuer_signed_jwt
      @disclosure_strings = disclosure_strings.freeze
    end

    def self.parse(sd_jwt_string)
      parts = sd_jwt_string.to_s.split("~", -1)
      issuer_signed_jwt = parts[0]
      disclosures = parts[1..]&.reject(&:empty?) || []
      new(issuer_signed_jwt: issuer_signed_jwt, disclosure_strings: disclosures)
    end

    def to_s
      ([@issuer_signed_jwt] + @disclosure_strings).join("~")
    end

    def payload
      JwtUtil.decode_payload(@issuer_signed_jwt)
    end

    # vc.type from W3C VC in SD-JWT payload (array or string)
    def credential_types
      vc = payload["vc"] || payload[:vc]
      return [] unless vc

      t = vc["type"] || vc[:type]
      case t
      when Array then t.map(&:to_s)
      when String then [t]
      else []
      end
    end

    def issuer
      (payload["iss"] || payload[:iss]).to_s
    end

    def jti
      (payload["jti"] || payload[:jti]).to_s
    end

    # Presentation: full SD-JWT string (holder releases whole object including selected disclosures)
    def for_presentation(include_disclosures: true)
      include_disclosures ? to_s : @issuer_signed_jwt
    end
  end
end
