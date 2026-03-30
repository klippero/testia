# frozen_string_literal: true

require "openssl"
require "json"
require "time"

module EUDI
  # Token Status List (TSL): registro append-only del estado de credenciales (por +jti+),
  # con cadena de hashes tipo «ledger» (cada bloque enlaza al anterior; alterar el pasado rompe la cadena).
  #
  # Inspiración: OAuth Status List / Bitstring Status List; aquí versión explícita por +jti+ para claridad en demo.
  class TokenStatusList
    class Error < StandardError; end

    STATUSES = %w[active revoked suspended].freeze

    attr_reader :mutex

    def initialize
      @mutex = Mutex.new
      @blocks = []
      @by_jti = {}
      @head_hash = genesis_hash
    end

    def self.genesis_hash
      @genesis_hash ||= OpenSSL::Digest::SHA256.hexdigest("EUDI_TSL_GENESIS_v1")
    end

    def genesis_hash
      self.class.genesis_hash
    end

    def head_hash
      @mutex.synchronize { @head_hash }
    end

    def length
      @mutex.synchronize { @blocks.size }
    end

    # Alta al emitir credencial (+jti+ del JWT).
    def register!(jti:, issuer_id:, meta: {})
      @mutex.synchronize do
        append_unlocked(operation: "register", jti: jti.to_s, issuer_id: issuer_id.to_s, status: "active",
          reason: nil, meta: meta)
      end
    end

    def revoke!(jti, reason: nil)
      @mutex.synchronize do
        rec = @by_jti[jti.to_s]
        raise Error, "jti desconocido en TSL: #{jti}" unless rec

        append_unlocked(operation: "revoke", jti: jti.to_s, issuer_id: rec[:issuer_id], status: "revoked",
          reason: reason&.to_s, meta: {})
      end
    end

    def suspend!(jti, reason: nil)
      @mutex.synchronize do
        rec = @by_jti[jti.to_s]
        raise Error, "jti desconocido en TSL: #{jti}" unless rec

        append_unlocked(operation: "suspend", jti: jti.to_s, issuer_id: rec[:issuer_id], status: "suspended",
          reason: reason&.to_s, meta: {})
      end
    end

    def status_for(jti)
      @mutex.synchronize { @by_jti[jti.to_s]&.dup }
    end

    def active?(jti)
      s = status_for(jti)
      s && s[:status] == "active"
    end

    def verify_chain!
      @mutex.synchronize { verify_chain_unlocked! }
    end

    def manifest_hash
      @mutex.synchronize { manifest_hash_unlocked }
    end

    def to_h(include_chain: false)
      @mutex.synchronize do
        h = manifest_hash_unlocked.merge("verified" => verify_chain_unlocked!)
        h["blocks"] = @blocks.map(&:dup) if include_chain
        h
      end
    end

    private

    def manifest_hash_unlocked
      {
        "tsl_version" => 1,
        "genesis_hash" => genesis_hash,
        "head_hash" => @head_hash,
        "block_count" => @blocks.size
      }
    end

    def append_unlocked(operation:, jti:, issuer_id:, status:, reason:, meta:)
      unless STATUSES.include?(status)
        raise ArgumentError, "status inválido: #{status}"
      end

      index = @blocks.size
      prev = @head_hash
      at = Time.now.utc.iso8601(3)
      meta_h = deep_stringify(meta.is_a?(Hash) ? meta : {})

      block_core = {
        "index" => index,
        "prev_hash" => prev,
        "operation" => operation,
        "jti" => jti,
        "issuer_id" => issuer_id,
        "status" => status,
        "at" => at,
        "reason" => reason,
        "meta" => meta_h
      }
      block_core.compact!
      canonical = JSON.generate(sort_keys_deep(block_core))
      block_hash = OpenSSL::Digest::SHA256.hexdigest(prev + canonical)

      block = block_core.merge("block_hash" => block_hash)
      @blocks << block.freeze
      @head_hash = block_hash

      case operation
      when "register"
        @by_jti[jti] = { jti: jti, issuer_id: issuer_id, status: status, block_index: index, at: at }
      when "revoke", "suspend"
        @by_jti[jti] = @by_jti[jti].merge(status: status, block_index: index, at: at)
      end

      block
    end

    def verify_chain_unlocked!
      h = genesis_hash
      @blocks.each_with_index do |b, i|
        return false unless b["index"] == i
        return false unless b["prev_hash"] == h

        core = b.except("block_hash")
        canonical = JSON.generate(sort_keys_deep(core))
        calc = OpenSSL::Digest::SHA256.hexdigest(h + canonical)
        return false unless calc == b["block_hash"]

        h = b["block_hash"]
      end
      h == @head_hash
    end

    def deep_stringify(obj)
      case obj
      when Hash
        obj.transform_keys(&:to_s).transform_values { |v| deep_stringify(v) }
      when Array
        obj.map { |e| deep_stringify(e) }
      else
        obj
      end
    end

    def sort_keys_deep(obj)
      case obj
      when Hash
        obj.keys.sort.each_with_object({}) { |k, h| h[k] = sort_keys_deep(obj[k]) }
      when Array
        obj.map { |e| sort_keys_deep(e) }
      else
        obj
      end
    end
  end
end
