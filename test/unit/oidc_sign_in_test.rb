# frozen_string_literal: true

require "test_helper"

class OidcSignInTest < ActiveSupport::TestCase
  teardown do
    Settings.reload!
  end

  def auth(email, verified: true)
    OmniAuth::AuthHash.new(provider: "oidc", uid: "sub-1", info: {email: email, email_verified: verified})
  end

  test "creates an account for a new verified email" do
    result = nil
    assert_difference("User.count", 1) { result = OidcSignIn.call(auth("New.User@Example.org")) }

    assert_equal "new.user@example.org", result.user.email
    assert result.user.persisted?
    assert_not result.user.admin?
  end

  test "signs in the existing account with the same email" do
    result = OidcSignIn.call(auth("LUCA@example.org"))

    assert_equal users(:luca), result.user
  end

  test "refuses an unverified email without touching accounts" do
    [false, nil, "false"].each do |verified|
      result = nil
      assert_no_difference("User.count") { result = OidcSignIn.call(auth("luca@example.org", verified: verified)) }

      assert_nil result.user
      assert_equal :unverified_email, result.error
    end
  end

  test "accepts the string true from userinfo" do
    assert_equal users(:luca), OidcSignIn.call(auth("luca@example.org", verified: "true")).user
  end

  test "refuses a missing email" do
    assert_equal :unverified_email, OidcSignIn.call(auth(nil)).error
    assert_equal :unverified_email, OidcSignIn.call(nil).error
  end

  test "refuses an email the signup rules reject" do
    result = nil
    assert_no_difference("User.count") { result = OidcSignIn.call(auth("not-an-email")) }

    assert_equal :invalid_account, result.error
  end

  test "new account is admin when listed" do
    Settings.oidc.admin_emails = "boss@example.org"

    assert OidcSignIn.call(auth("boss@example.org")).user.admin?
  end

  test "admin list promotes and demotes existing accounts" do
    Settings.oidc.admin_emails = "luca@example.org"
    assert OidcSignIn.call(auth("luca@example.org")).user.reload.admin?

    assert_not OidcSignIn.call(auth("admin@example.org")).user.reload.admin?
  end

  test "without an admin list existing admin rights are kept" do
    assert OidcSignIn.call(auth("admin@example.org")).user.reload.admin?
    assert_not OidcSignIn.call(auth("luca@example.org")).user.reload.admin?
  end
end
