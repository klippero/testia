# frozen_string_literal: true

# Carteras en memoria por identificador de titular (sesión). Hilos: un mutex por proceso.
Rails.application.config.after_initialize do
  x = Rails.application.config.x
  x.eudi_wallets_mutex = Mutex.new
  x.eudi_wallets = {}
end
