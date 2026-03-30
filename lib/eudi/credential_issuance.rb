# frozen_string_literal: true

module EUDI
  # Flujo de emisión EUDI: el emisor firma el SD-JWT, el emisor se da de alta en el
  # trust registry (clave pública + tipos permitidos) y la credencial se entrega a la cartera.
  module CredentialIssuance
    module_function

    # +issuer+ — genera el SD-JWT con +issue_credential+.
    # +trust_registry+ — siempre registra al emisor (+issuer_id+, +public_key+) tras emitir.
    # +wallet+ — si se pasa, almacena la credencial (p. ej. cartera en la misma app); si es +nil+, solo emite y registra.
    # +allowed_credential_types+ — restricción en el registro; si es nil, se usan los tipos de la credencial emitida.
    # +metadata+ — metadatos opcionales de la entrada del registro.
    # +token_status_list+ — si se pasa, registra el +jti+ como +active+ en el TSL (ledger con cadena de hashes).
    def deliver!(issuer:, trust_registry:, wallet: nil, types:, credential_subject:,
                 allowed_credential_types: nil, metadata: {}, token_status_list: nil, **issue_opts)
      cred = issuer.issue_credential(types: types, credential_subject: credential_subject, **issue_opts)

      acr = allowed_credential_types.nil? ? cred.credential_types : Array.wrap(allowed_credential_types)
      trust_registry.register(
        issuer_id: issuer.issuer_id,
        public_key: issuer.public_key,
        metadata: metadata,
        allowed_credential_types: acr.presence
      )

      if token_status_list
        token_status_list.register!(
          jti: cred.jti,
          issuer_id: issuer.issuer_id,
          meta: { "source" => "credential_issuance" }
        )
      end

      wallet.add(cred) if wallet
      cred
    end
  end
end
