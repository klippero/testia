# frozen_string_literal: true

# Si `bundle install` falla al compilar extensiones (bigdecimal, erb, bootsnap, etc.):
#   macOS: instala o repara herramientas de desarrollo y acepta la licencia:
#     xcode-select --install
#     sudo xcodebuild -license accept
#   Luego: bundle install
#   Comprueba el compilador: bin/check-build-env

source "https://rubygems.org"

ruby file: ".ruby-version"

gem "rails", "~> 8.1.2"
gem "sqlite3", ">= 2.1"
gem "puma", ">= 5.0"

gem "tzinfo-data", platforms: %i[ windows jruby ]

gem "bootsnap", require: false

group :development, :test do
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"
  gem "bundler-audit", require: false
  gem "brakeman", require: false
  gem "rubocop-rails-omakase", require: false
end
