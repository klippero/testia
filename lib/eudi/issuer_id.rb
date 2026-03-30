# frozen_string_literal: true

module EUDI
  # Normalización de identificadores de emisor (+iss+) para comparación en registro de confianza.
  module IssuerId
    module_function

    def normalize(issuer_id)
      s = issuer_id.to_s.strip
      return s if s.length <= 1

      s.end_with?("/") ? s.chomp("/") : s
    end
  end
end
