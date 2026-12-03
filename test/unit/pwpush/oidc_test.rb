# frozen_string_literal: true

require "test_helper"

class Pwpush::OidcTest < ActiveSupport::TestCase
  teardown do
    Settings.reload!
  end

  test "disabled without an issuer" do
    Settings.oidc.issuer = nil

    assert_not Pwpush::Oidc.enabled?
    assert_not Pwpush::Oidc.only?
    assert_empty Pwpush::Oidc.devise_controllers
    assert_equal :strict, Pwpush::Oidc.session_same_site
  end

  test "session cookie is Lax when enabled so the provider callback keeps the session" do
    assert_equal :lax, Pwpush::Oidc.session_same_site
  end

  test "disabled on the public gateway" do
    ENV["PWP_PUBLIC_GATEWAY"] = "true"

    assert_not Pwpush::Oidc.enabled?
  ensure
    ENV.delete("PWP_PUBLIC_GATEWAY")
  end

  test "only accepts boolean strings from the environment" do
    Settings.oidc.only = "true"
    assert Pwpush::Oidc.only?

    Settings.oidc.only = "false"
    assert_not Pwpush::Oidc.only?
  end

  test "admin emails accept a comma-separated string or a list" do
    Settings.oidc.admin_emails = " Admin@Example.org, ,ops@example.org "
    assert_equal %w[admin@example.org ops@example.org], Pwpush::Oidc.admin_emails

    Settings.oidc.admin_emails = ["admin@example.org", "Ops@example.org"]
    assert_equal %w[admin@example.org ops@example.org], Pwpush::Oidc.admin_emails
  end

  test "redirect uri defaults to the override base url" do
    Settings.oidc.redirect_uri = nil
    Settings.override_base_url = "https://pwpush.example.org/"

    assert_equal "https://pwpush.example.org/users/auth/oidc/callback", Pwpush::Oidc.redirect_uri
  end

  test "validate! names the missing settings" do
    Settings.oidc.client_id = nil
    Settings.oidc.redirect_uri = nil
    Settings.override_base_url = nil

    error = assert_raises(ArgumentError) { Pwpush::Oidc.validate! }
    assert_includes error.message, "PWP__OIDC__CLIENT_ID"
    assert_includes error.message, "PWP__OVERRIDE_BASE_URL"
  end

  test "strategy uses PKCE and basic client authentication with a secret" do
    Settings.oidc.client_secret = "s3cret"

    options = Pwpush::Oidc.strategy_options
    assert options[:pkce]
    assert_equal :basic, options[:client_auth_method]
    assert_equal "s3cret", options[:client_options][:secret]
    assert_equal %w[openid email profile], options[:scope]
    assert_equal "http://www.example.com", options[:full_host]
  end

  test "strategy without a secret is a public client" do
    Settings.oidc.client_secret = ""

    options = Pwpush::Oidc.strategy_options
    assert options[:pkce]
    assert_equal :client_secret_post, options[:client_auth_method]
    assert_nil options[:client_options][:secret]
  end
end
