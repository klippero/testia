# frozen_string_literal: true

require_relative "test_helper"

class EudiTrustRegistryTest < Minitest::Test
  def setup
    @issuer = EUDI::Issuer.new(issuer_id: "https://pid.example.gov")
    @registry = EUDI::TrustRegistry.new
    @registry.register(
      issuer_id: "https://pid.example.gov",
      public_key: @issuer.public_key,
      metadata: { "name" => "PID nacional" },
      allowed_credential_types: %w[PersonIdentificationData]
    )
  end

  def test_trusted_and_fetch
    assert @registry.trusted?("https://pid.example.gov")
    assert @registry.trusted?("https://pid.example.gov/")
    entry = @registry.fetch("https://pid.example.gov/")
    assert_equal "PID nacional", entry.metadata["name"]
  end

  def test_verify_credential_success
    cred = @issuer.issue_credential(
      types: ["PersonIdentificationData"],
      credential_subject: { "sub" => "user1" }
    )

    result = @registry.verify_credential(cred)
    assert_equal "user1", result["payload"]["vc"]["credentialSubject"]["sub"]
    assert_instance_of EUDI::TrustEntry, result["entry"]
  end

  def test_unknown_issuer_rejected
    other = EUDI::Issuer.new(issuer_id: "https://evil.example")
    cred = other.issue_credential(types: ["PersonIdentificationData"], credential_subject: {})

    error = assert_raises(ArgumentError) { @registry.verify_credential(cred) }
    assert_match(/no fiable/, error.message)
  end

  def test_credential_type_not_allowed
    mdl_iss = EUDI::Issuer.new(issuer_id: "https://mdl.example")
    @registry.register(
      issuer_id: "https://mdl.example",
      public_key: mdl_iss.public_key,
      allowed_credential_types: ["EuDrivingLicence"]
    )

    ok = mdl_iss.issue_credential(types: ["EuDrivingLicence"], credential_subject: {})
    @registry.verify_credential(ok)

    wrong = mdl_iss.issue_credential(types: ["PersonIdentificationData"], credential_subject: {})
    error = assert_raises(ArgumentError) { @registry.verify_credential(wrong) }
    assert_match(/no permitido/, error.message)
  end

  def test_unregister
    @registry.unregister("https://pid.example.gov")
    refute @registry.trusted?("https://pid.example.gov")
  end

  def test_register_without_public_key_cannot_verify
    reg = EUDI::TrustRegistry.new
    reg.register(issuer_id: "https://pid.example.gov", metadata: { "x" => 1 })

    cred = @issuer.issue_credential(types: ["PersonIdentificationData"], credential_subject: {})
    error = assert_raises(ArgumentError) { reg.verify_credential(cred) }
    assert_match(/sin clave pública/, error.message)
  end
end
