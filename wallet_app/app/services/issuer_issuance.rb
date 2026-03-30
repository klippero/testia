# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

# Cliente HTTP: la cartera solicita emisión al emisor (app separada).
class IssuerIssuance
  class Error < StandardError; end

  # Devuelve el SD-JWT compacto (string).
  def self.request_deliver(base_url:, types:, credential_subject:, registry_metadata: nil, open_timeout: 5, read_timeout: 30)
    uri = URI.parse("#{base_url.to_s.strip.chomp("/")}/api/v1/issuance/deliver")
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = (uri.scheme == "https")
    http.open_timeout = open_timeout
    http.read_timeout = read_timeout

    body = {
      "types" => Array(types).map(&:to_s),
      "credential_subject" => deep_stringify(credential_subject)
    }
    body["registry_metadata"] = deep_stringify(registry_metadata) if registry_metadata.present?

    req = Net::HTTP::Post.new(uri.request_uri)
    req["Content-Type"] = "application/json"
    req["Accept"] = "application/json"
    req.body = JSON.generate(body)

    res = http.request(req)
    parsed =
      begin
        JSON.parse(res.body)
      rescue JSON::ParserError
        {}
      end

    unless res.is_a?(Net::HTTPSuccess)
      msg = parsed["error"].presence || "#{res.code} #{res.message}"
      snippet = res.body.to_s.byteslice(0, 240)
      raise Error, "Emisor: #{msg}#{snippet.present? ? " — #{snippet}" : ""}"
    end

    sd = parsed["sd_jwt"].to_s
    raise Error, "El emisor no devolvió sd_jwt" if sd.blank?

    sd
  end

  def self.deep_stringify(obj)
    case obj
    when Hash
      obj.transform_keys(&:to_s).transform_values { |v| deep_stringify(v) }
    when Array
      obj.map { |e| deep_stringify(e) }
    else
      obj
    end
  end
end
