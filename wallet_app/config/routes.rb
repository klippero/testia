# frozen_string_literal: true

Rails.application.routes.draw do
  root "identify#show"

  get "identify", to: "identify#show", as: :identify
  post "identify", to: "identify#create"
  delete "identify", to: "identify#destroy", as: :clear_identify

  get "wallet", to: "wallet#show", as: :wallet
  post "wallet/credentials", to: "wallet#create_credential", as: :wallet_credentials
  post "wallet/issuance/request", to: "wallet#request_issuance", as: :wallet_request_issuance
end
