# frozen_string_literal: true

# OpenID Connect sign-in (Pwpush::Oidc, OIDC.md). Nothing changes unless
# PWP__OIDC__ISSUER is set.

# The main autoloader is not set up yet while initializers run.
require_relative "../../lib/pwpush/oidc"

if Pwpush::Oidc.enabled?
  Pwpush::Oidc.validate!

  Devise.setup do |config|
    config.omniauth :openid_connect, Pwpush::Oidc.strategy_options
  end

  # Keep the authorization code and state of the callback out of the request logs.
  Rails.application.config.filter_parameters += [/\Acode\z/, /\Astate\z/]

  # With OIDC as the only sign-in, accounts come from the identity provider alone.
  Settings.disable_signups = true if Pwpush::Oidc.only?
end
