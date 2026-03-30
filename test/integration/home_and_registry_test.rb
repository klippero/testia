# frozen_string_literal: true

require "test_helper"

class HomeAndRegistryTest < ActionDispatch::IntegrationTest
  test "home enlaces a cartera externa y registro" do
    get root_path
    assert_response :success
    assert_includes response.body, "localhost:3001"
    assert_includes response.body, "Cartera titular"
    assert_includes response.body, registry_path
    assert_includes response.body, "Estado del registro de confianza"
    assert_includes response.body, tsl_path
  end

  test "página del registro responde" do
    get registry_path
    assert_response :success
    assert_includes response.body, "Registro de confianza"
  end
end
