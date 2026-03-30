# frozen_string_literal: true

require_relative "test_helper"

class EudiIssuerTest < Minitest::Test
  def test_issuer_generates_keys
    iss = EUDI::Issuer.new(issuer_id: "https://issuer.pid.example")

    assert_instance_of OpenSSL::PKey::EC, iss.private_key
    assert_instance_of OpenSSL::PKey::EC, iss.public_key
    assert iss.private_key.private_key?
    refute iss.public_key.private_key?
  end

  def test_issue_credential_returns_signed_credential
    iss = EUDI::Issuer.new(issuer_id: "https://issuer.pid.example")
    cred = iss.issue_credential(
      types: ["PersonIdentificationData"],
      credential_subject: { "given_name" => "Ana", "family_name" => "López" }
    )

    assert_instance_of EUDI::Credential, cred
    assert_equal "https://issuer.pid.example", cred.issuer
    assert_includes cred.credential_types, "VerifiableCredential"
    assert_includes cred.credential_types, "PersonIdentificationData"

    payload = iss.verify_issued_token(cred.sd_jwt_raw)
    assert_equal "Ana", payload["vc"]["credentialSubject"]["given_name"]
  end

  def test_issue_credential_unique_jti
    iss = EUDI::Issuer.new(issuer_id: "https://issuer.example")
    a = iss.issue_credential(types: ["EuDrivingLicence"], credential_subject: {})
    b = iss.issue_credential(types: ["EuDrivingLicence"], credential_subject: {})

    pa = iss.verify_issued_token(a.sd_jwt_raw)
    pb = iss.verify_issued_token(b.sd_jwt_raw)
    refute_equal pa["jti"], pb["jti"]
  end

  def test_optional_injected_private_key
    ec = OpenSSL::PKey::EC.generate("prime256v1")
    iss = EUDI::Issuer.new(issuer_id: "https://x.example", private_key: ec)

    assert_equal ec.to_pem, iss.private_key.to_pem
  end
end
