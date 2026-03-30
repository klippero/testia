# frozen_string_literal: true

require "test_helper"

class TslApiTest < ActionDispatch::IntegrationTest
  test "GET api tsl manifiesto y estado por jti" do
    post "/api/v1/issuance/deliver",
      params: {
        types: ["PersonIdentificationData"],
        credential_subject: { "given_name" => "TSL" }
      },
      as: :json
    jti = JSON.parse(response.body)["jti"]

    get "/api/v1/tsl"
    assert_response :success
    body = JSON.parse(response.body)
    assert_equal true, body["verified"]
    assert body["head_hash"].present?

    get "/api/v1/tsl/status", params: { jti: jti }
    assert_response :success
    st = JSON.parse(response.body)
    assert_equal true, st["active"]
    assert_equal "active", st["status"]

    post "/api/v1/tsl/revoke", params: { jti: jti, reason: "test" }, as: :json
    assert_response :success

    get "/api/v1/tsl/status", params: { jti: jti }
    assert_response :success
    refute JSON.parse(response.body)["active"]
  end
end
