# frozen_string_literal: true

class RegistryController < ActionController::Base
  layout false

  def show
    @registry = Rails.application.config.x.eudi.trust_registry
    @entries = @registry.entries
  end
end
