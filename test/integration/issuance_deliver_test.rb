# frozen_string_literal: true

require "test_helper"

class IssuanceDeliverTest < ActionDispatch::IntegrationTest
  test "POST issuance/deliver emisor config registra y devuelve sd_jwt" do
    reg = Rails.application.config.x.eudi.trust_registry
    issuer = Rails.application.config.x.eudi.issuer

    post "/api/v1/issuance/deliver",
      params: {
        types: ["PersonIdentificationData"],
        credential_subject: { "given_name" => "API", "family_name" => "Test" }
      },
      as: :json

    assert_response :success
    body = JSON.parse(response.body)
    assert body["sd_jwt"].present?
    assert_equal issuer.issuer_id, body["issuer"]
    assert body["jti"].present?
    assert_equal true, body.dig("tsl", "chain_verified")

    assert reg.trusted?(issuer.issuer_id)
    tsl = Rails.application.config.x.eudi.token_status_list
    assert tsl.active?(body["jti"])
  end
end
