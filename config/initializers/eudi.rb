# frozen_string_literal: true

# Emisor, cartera del titular y registro de confianza (memoria compartida en el proceso).
Rails.application.config.after_initialize do
  x = Rails.application.config.x
  x.eudi ||= ActiveSupport::OrderedOptions.new
  x.eudi.trust_registry ||= EUDI::TrustRegistry.new
  x.eudi.token_status_list ||= EUDI::TokenStatusList.new
  x.eudi.issuer ||= EUDI::Issuer.new(
    issuer_id: ENV.fetch("EUDI_ISSUER_ID", "https://issuer.localhost")
  )
end
