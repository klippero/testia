# frozen_string_literal: true

class Api::V1::HealthController < Api::V1::BaseController
  def show
    render json: { status: "ok", service: "testia-eudi", framework: "rails" }
  end
end
