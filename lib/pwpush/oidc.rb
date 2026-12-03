# frozen_string_literal: true

module Pwpush
  # OpenID Connect sign-in, configured with Settings.oidc (PWP__OIDC__* environment
  # variables). Disabled unless an issuer is set. See OIDC.md.
  module Oidc
    PROVIDER = :oidc
    CALLBACK_PATH = "/users/auth/#{PROVIDER}/callback"
    DEFAULT_BUTTON_LABEL = "Sign in with SSO"
    DEFAULT_SCOPE = "openid email profile"

    module_function

    # The public gateway serves only push pages, so it never offers sign-in.
    def enabled?
      !ENV.key?("PWP_PUBLIC_GATEWAY") && setting(:issuer).present?
    end

    def only?
      enabled? && ActiveModel::Type::Boolean.new.cast(setting(:only)) == true
    end

    # The first-run setup creates a local administrator. It is not needed when the admin
    # list names administrators, and impossible when passwords are off.
    def replaces_first_run?
      enabled? && (only? || admin_emails.any?)
    end

    def button_label
      setting(:button_label).presence || DEFAULT_BUTTON_LABEL
    end

    # Accepts a comma-separated string or a list (PWP__OIDC__ADMIN_EMAILS__0, ...).
    def admin_emails
      Array(setting(:admin_emails))
        .flat_map { |value| value.to_s.split(",") }
        .map { |email| email.strip.downcase }
        .compact_blank
    end

    # Devise refuses an omniauth_callbacks controller unless User is omniauthable.
    def devise_controllers
      enabled? ? {omniauth_callbacks: "users/oidc_callbacks"} : {}
    end

    # The provider sends the browser back to the callback with a cross-site GET, which
    # carries a Lax session cookie but not a Strict one, and the session holds the
    # OIDC state, nonce and PKCE verifier.
    def session_same_site
      enabled? ? :lax : :strict
    end

    def redirect_uri
      setting(:redirect_uri).presence ||
        (Settings.override_base_url.presence && "#{Settings.override_base_url.chomp("/")}#{CALLBACK_PATH}")
    end

    # Fails at boot instead of starting with a half-configured provider.
    def validate!
      missing = []
      missing << "PWP__OIDC__CLIENT_ID" if setting(:client_id).blank?
      missing << "PWP__OIDC__REDIRECT_URI or PWP__OVERRIDE_BASE_URL" if redirect_uri.blank?
      return if missing.empty?

      raise ArgumentError, "OpenID Connect sign-in is enabled (PWP__OIDC__ISSUER) but #{missing.join(" and ")} is not set"
    end

    # Options for OmniAuth::Strategies::OpenIDConnect. PKCE is always on; without a
    # client secret the client is public and authenticates with PKCE alone.
    def strategy_options
      secret = setting(:client_secret).presence
      {
        name: PROVIDER,
        issuer: setting(:issuer),
        discovery: true,
        scope: (setting(:scope).presence || DEFAULT_SCOPE).split,
        response_type: :code,
        pkce: true,
        # OmniAuth builds URLs from this origin rather than from the request Host header.
        full_host: URI.join(redirect_uri, "/").to_s.chomp("/"),
        # rack-oauth2 sends client_id and client_secret in the request body for any
        # method it does not handle itself; with no secret that is a public client.
        client_auth_method: secret ? :basic : :client_secret_post,
        client_options: {
          identifier: setting(:client_id),
          secret: secret,
          redirect_uri: redirect_uri
        }
      }
    end

    def setting(key)
      Settings.oidc&.public_send(key)
    end
  end
end
