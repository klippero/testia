# frozen_string_literal: true

require_relative "test_helper"

class EudiTokenStatusListTest < Minitest::Test
  def setup
    @tsl = EUDI::TokenStatusList.new
  end

  def test_register_revoke_chain_verifies
    assert @tsl.verify_chain!

    @tsl.register!(jti: "jti-1", issuer_id: "https://i.example", meta: { "n" => 1 })
    assert @tsl.active?("jti-1")
    assert @tsl.verify_chain!

    @tsl.revoke!("jti-1", reason: "demo")
    refute @tsl.active?("jti-1")
    assert_equal "revoked", @tsl.status_for("jti-1")[:status]
    assert @tsl.verify_chain!
  end

  def test_suspend_and_unknown_revoke_raises
    @tsl.register!(jti: "x", issuer_id: "https://i", meta: {})
    @tsl.suspend!("x", reason: "hold")
    assert_equal "suspended", @tsl.status_for("x")[:status]

    assert_raises(EUDI::TokenStatusList::Error) { @tsl.revoke!("no-existe") }
  end

  def test_manifest_and_length
    assert_equal 0, @tsl.length
    @tsl.register!(jti: "a", issuer_id: "https://i", meta: {})
    assert_equal 1, @tsl.length
    m = @tsl.manifest_hash
    assert_equal 1, m["block_count"]
    assert_equal m["head_hash"], @tsl.head_hash
  end
end
