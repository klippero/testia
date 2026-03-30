# frozen_string_literal: true

class TslController < ActionController::Base
  layout false

  def show
    @tsl = Rails.application.config.x.eudi.token_status_list
    @data = @tsl.to_h(include_chain: true)
  end
end
