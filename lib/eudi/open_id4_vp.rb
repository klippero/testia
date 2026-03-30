# frozen_string_literal: true

require "json"
require "securerandom"
require "set"

module EUDI
  # Builds OpenID4VP authorization response payloads (vp_token + presentation_submission).
  # Shape follows OpenID for Verifiable Presentations — Authorization Response.
  module OpenId4Vp
    module_function

    # presentation_definition: Hash (parsed JSON) with id, input_descriptors
    # credentials: { input_descriptor_id => EUDI::Credential }
    def build_authorization_response(presentation_definition:, credentials:)
      def_id = presentation_definition["id"] || presentation_definition[:id]
      inputs = presentation_definition["input_descriptors"] || presentation_definition[:input_descriptors] || []

      vp_tokens = []
      descriptor_map = []

      inputs.each_with_index do |desc, index|
        id = desc["id"] || desc[:id]
        cred = credentials[id] || credentials[id.to_s]
        raise ArgumentError, "Sin credencial para input_descriptor #{id.inspect}" unless cred

        vp_tokens << cred.sd_jwt_raw

        descriptor_map << {
          "id" => id.to_s,
          "format" => cred.format,
          "path" => "$.vp_token[#{index}]"
        }
      end

      {
        "vp_token" => vp_tokens.size == 1 ? vp_tokens[0] : vp_tokens,
        "presentation_submission" => {
          "id" => SecureRandom.uuid,
          "definition_id" => def_id.to_s,
          "descriptor_map" => descriptor_map
        }
      }
    end

    # Match credentials to input_descriptors by credential type (constraints.paths filter simplified).
    def match_credentials(presentation_definition:, wallet:)
      inputs = presentation_definition["input_descriptors"] || presentation_definition[:input_descriptors] || []
      matched = {}
      used = Set.new

      inputs.each do |desc|
        id = desc["id"] || desc[:id]
        types = extract_required_types(desc)
        cred =
          if types.empty?
            wallet.first_unused_credential(exclude_ids: used)
          else
            wallet.find_credential_by_types(types, exclude_ids: used)
          end
        raise ArgumentError, "No hay credencial compatible con #{id}" unless cred

        matched[id.to_s] = cred
        used.add(cred.id)
      end

      matched
    end

    def extract_required_types(input_descriptor)
      constraints = input_descriptor["constraints"] || input_descriptor[:constraints]
      return [] unless constraints

      fields = constraints["fields"] || constraints[:fields] || []
      types = []

      fields.each do |field|
        filter = field["filter"] || field[:filter]
        next unless filter

        const = filter["const"] || filter[:const]
        types << const if const
      end

      types
    end
  end
end
