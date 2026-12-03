# frozen_string_literal: true

require "test_helper"

class OidcSessionStoreTest < ActiveSupport::TestCase
  teardown do
    Settings.reload!
    load Rails.root.join("config/initializers/session_store.rb")
  end

  test "secure session cookie is Lax while OIDC sign-in is enabled" do
    Settings.secure_cookies = true

    load Rails.root.join("config/initializers/session_store.rb")

    session_options = PasswordPusher::Application.config.session_options
    assert_equal true, session_options[:secure]
    assert_equal :lax, session_options[:same_site]
  end
end
