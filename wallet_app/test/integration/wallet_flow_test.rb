# frozen_string_literal: true

require "test_helper"

class WalletFlowTest < ActionDispatch::IntegrationTest
  test "sin sesión la cartera redirige al identificador" do
    get "/wallet"
    assert_redirected_to "/identify"
    follow_redirect!
    assert_response :success
    assert_includes response.body, "Identificador del titular"
  end

  test "flujo identificador y añadir credencial" do
    post "/identify", params: { holder_sub: "did:test:holder-1" }
    assert_redirected_to "/wallet"
    follow_redirect!
    assert_includes response.body, "did:test:holder-1"

    issuer = EUDI::Issuer.new(issuer_id: "https://wallet-app.example")
    cred = issuer.issue_credential(
      types: ["PersonIdentificationData"],
      credential_subject: { "given_name" => "W" }
    )

    post "/wallet/credentials", params: { sd_jwt_raw: cred.sd_jwt_raw }
    assert_redirected_to "/wallet"
    follow_redirect!
    assert_includes response.body, "Credencial añadida"
    assert_includes response.body, "PersonIdentificationData"
  end

  test "cerrar sesión borra titular y vuelve al formulario" do
    post "/identify", params: { holder_sub: "did:test:holder-2" }
    assert_response :redirect
    delete "/identify"
    assert_redirected_to "/identify"
    get "/wallet"
    assert_redirected_to "/identify"
  end

  test "solicitar emisión al emisor guarda credencial" do
    post "/identify", params: { holder_sub: "did:test:holder-issue" }

    raw = EUDI::Issuer.new(issuer_id: "https://stub-issuer.example").issue_credential(
      types: ["PersonIdentificationData"],
      credential_subject: { "given_name" => "Stub" }
    ).sd_jwt_raw

    stub_request(:post, "http://localhost:3000/api/v1/issuance/deliver").to_return(
        status: 200,
        body: { sd_jwt: raw, issuer: "https://stub-issuer.example" }.to_json,
        headers: { "Content-Type" => "application/json" }
      )

    post "/wallet/issuance/request", params: { given_name: "Ana", family_name: "López" }
    assert_redirected_to "/wallet"
    follow_redirect!
    assert_includes response.body, "emitida por el emisor"
    assert_includes response.body, "PersonIdentificationData"
  end
end
