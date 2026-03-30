# frozen_string_literal: true

require "test_helper"

class ApiV1EudiTest < ActionDispatch::IntegrationTest
  test "health returns ok" do
    get "/api/v1/health"
    assert_response :success
    body = JSON.parse(response.body)
    assert_equal "ok", body["status"]
  end

  test "demo issue returns sd_jwt" do
    post "/api/v1/demo/issue",
      params: {
        issuer_id: "https://issuer.example",
        types: ["PersonIdentificationData"],
        credential_subject: { "given_name" => "Test" }
      },
      as: :json
    assert_response :success
    body = JSON.parse(response.body)
    assert body["sd_jwt"].present?
    assert_includes body["credential_types"], "PersonIdentificationData"
    assert body["jti"].present?

    reg = Rails.application.config.x.eudi.trust_registry
    assert reg.trusted?("https://issuer.example")
    assert Rails.application.config.x.eudi.token_status_list.active?(body["jti"])
  end
end
