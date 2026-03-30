# frozen_string_literal: true

require "base64"
require "json"
require_relative "test_helper"

class EudiWalletTest < Minitest::Test
  def minimal_sd_jwt(types:, issuer: "https://issuer.pid.example")
    header = Base64.urlsafe_encode64({ "alg" => "ES256", "typ" => "JWT" }.to_json, padding: false)
    body = Base64.urlsafe_encode64(
      { "vc" => { "type" => types }, "iss" => issuer }.to_json,
      padding: false
    )
    "#{header}.#{body}.sig"
  end

  def test_wallet_adds_credential_and_parses_types
    w = EUDI::Wallet.new(holder_sub: "did:example:holder1")
    raw = minimal_sd_jwt(types: %w[VerifiableCredential PersonIdentificationData])
    c = w.add(sd_jwt_raw: raw)

    assert_equal %w[VerifiableCredential PersonIdentificationData], c.credential_types
    assert_equal "https://issuer.pid.example", c.issuer
  end

  def test_openid4vp_authorize_single_descriptor
    w = EUDI::Wallet.new(holder_sub: "did:example:holder1")
    pid_raw = minimal_sd_jwt(types: %w[VerifiableCredential PersonIdentificationData])
    w.add(sd_jwt_raw: pid_raw)

    pd = {
      "id" => "pd1",
      "input_descriptors" => [
        {
          "id" => "pid",
          "constraints" => {
            "fields" => [
              {
                "path" => ["$.vc.type"],
                "filter" => { "const" => "PersonIdentificationData" }
              }
            ]
          }
        }
      ]
    }

    resp = w.authorize(pd)
    assert_equal "pd1", resp["presentation_submission"]["definition_id"]
    assert_equal pid_raw, resp["vp_token"]
    assert_equal "dc+sd-jwt", resp["presentation_submission"]["descriptor_map"][0]["format"]
  end

  def test_openid4vp_two_descriptors_two_credentials
    w = EUDI::Wallet.new(holder_sub: "did:example:holder2")
    w.add(sd_jwt_raw: minimal_sd_jwt(types: %w[VerifiableCredential PersonIdentificationData]))
    w.add(sd_jwt_raw: minimal_sd_jwt(types: %w[VerifiableCredential EuDrivingLicence]))

    pd = {
      "id" => "pd2",
      "input_descriptors" => [
        {
          "id" => "pid",
          "constraints" => {
            "fields" => [{ "filter" => { "const" => "PersonIdentificationData" } }]
          }
        },
        {
          "id" => "mdl",
          "constraints" => {
            "fields" => [{ "filter" => { "const" => "EuDrivingLicence" } }]
          }
        }
      ]
    }

    resp = w.authorize(pd)
    tokens = resp["vp_token"]
    assert_instance_of Array, tokens
    assert_equal 2, tokens.size
    assert_equal 2, resp["presentation_submission"]["descriptor_map"].size
  end

  def test_sd_jwt_parse_with_disclosures
    raw = minimal_sd_jwt(types: ["VerifiableCredential"]) + "~eyJ..." 
    s = EUDI::SdJwtVc.parse(raw)
    assert_equal 1, s.disclosure_strings.size
  end

  def test_wallet_generates_ec_p256_keypair
    w = EUDI::Wallet.new(holder_sub: "did:example:holder1")

    assert_instance_of OpenSSL::PKey::EC, w.private_key
    assert_instance_of OpenSSL::PKey::EC, w.public_key
    assert w.private_key.private_key?, "debe tener componente privada"
    refute w.public_key.private_key?, "la clave pública no debe exponer la privada"
    assert_equal "prime256v1", w.private_key.group.curve_name
  end

  def test_wallet_keypair_unique_per_instance
    a = EUDI::Wallet.new(holder_sub: "did:a")
    b = EUDI::Wallet.new(holder_sub: "did:b")

    refute_equal a.private_key.to_pem, b.private_key.to_pem
  end

  def test_sign_and_verify_roundtrip
    w = EUDI::Wallet.new(holder_sub: "did:example:holder1")
    msg = "presentación OID4VP"
    sig = w.sign(msg)

    assert w.verify(sig, msg)
    refute w.verify(sig, "#{msg}x")
  end

  def test_optional_injected_private_key
    ec = OpenSSL::PKey::EC.generate("prime256v1")
    w = EUDI::Wallet.new(holder_sub: "did:x", private_key: ec)

    assert_equal ec.to_pem, w.private_key.to_pem
  end

  def test_credential_wallet_ui_summary_on_broken_payload
    h = Base64.urlsafe_encode64({ "alg" => "ES256" }.to_json, padding: false)
    p = Base64.urlsafe_encode64("{{{", padding: false)
    c = EUDI::Credential.new(sd_jwt_raw: "#{h}.#{p}.sig")
    s = c.wallet_ui_summary

    assert s[:parse_error]
    assert_nil s[:issuer]
    assert_empty s[:types]
  end
end
