Rails.application.routes.draw do
  root "home#index"

  get "registry", to: "registry#show", as: :registry
  get "tsl", to: "tsl#show", as: :tsl

  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api do
    namespace :v1 do
      get "health", to: "health#show"
      post "demo/issue", to: "demo#issue"
      post "demo/verify", to: "demo#verify"
      post "issuance/deliver", to: "issuance#deliver"
      get "tsl", to: "tsl#show"
      get "tsl/status", to: "tsl#status", as: :tsl_status
      post "tsl/revoke", to: "tsl#revoke"
      post "tsl/suspend", to: "tsl#suspend"
    end
  end
end
