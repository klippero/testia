# frozen_string_literal: true

require_relative "test_helper"

class EudiCredentialIssuanceTest < Minitest::Test
  def test_deliver_issues_registers_issuer_and_adds_to_wallet
    issuer = EUDI::Issuer.new(issuer_id: "https://issuance.example")
    reg = EUDI::TrustRegistry.new
    wallet = EUDI::Wallet.new(holder_sub: "did:example:holder")

    cred = EUDI::CredentialIssuance.deliver!(
      issuer: issuer,
      trust_registry: reg,
      wallet: wallet,
      types: ["PersonIdentificationData"],
      credential_subject: { "given_name" => "A" },
      metadata: { "test" => true }
    )

    assert_instance_of EUDI::Credential, cred
    assert reg.trusted?(issuer.issuer_id)
    assert_equal 1, wallet.credentials.size
    assert_includes wallet.credentials, cred

    result = reg.verify_credential(cred)
    assert_equal "A", result["payload"]["vc"]["credentialSubject"]["given_name"]
  end

  def test_deliver_with_token_status_list_registers_jti
    issuer = EUDI::Issuer.new(issuer_id: "https://tsl.example")
    reg = EUDI::TrustRegistry.new
    tsl = EUDI::TokenStatusList.new

    cred = EUDI::CredentialIssuance.deliver!(
      issuer: issuer,
      trust_registry: reg,
      wallet: nil,
      types: ["PersonIdentificationData"],
      credential_subject: {},
      token_status_list: tsl
    )

    assert cred.jti.present?
    assert tsl.active?(cred.jti)
    assert tsl.verify_chain!
  end

  def test_deliver_second_time_refreshes_registry_entry
    issuer = EUDI::Issuer.new(issuer_id: "https://refresh.example")
    reg = EUDI::TrustRegistry.new
    wallet = EUDI::Wallet.new(holder_sub: "did:x")

    EUDI::CredentialIssuance.deliver!(
      issuer: issuer,
      trust_registry: reg,
      wallet: wallet,
      types: ["PersonIdentificationData"],
      credential_subject: { "given_name" => "1" }
    )
    EUDI::CredentialIssuance.deliver!(
      issuer: issuer,
      trust_registry: reg,
      wallet: wallet,
      types: ["PersonIdentificationData"],
      credential_subject: { "given_name" => "2" }
    )

    assert reg.trusted?(issuer.issuer_id)
    assert_equal 2, wallet.credentials.size
    last = wallet.credentials.last
    gn = last.sd_jwt.payload.dig("vc", "credentialSubject", "given_name")
    assert_equal "2", gn
  end
end
