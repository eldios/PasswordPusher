# frozen_string_literal: true

require "test_helper"

class OidcSignInIntegrationTest < ActionDispatch::IntegrationTest
  setup do
    OmniAuth.config.test_mode = true
  end

  teardown do
    OmniAuth.config.mock_auth[:oidc] = nil
    OmniAuth.config.test_mode = false
    Settings.reload!
    Rails.application.reload_routes!
  end

  def mock_identity(email, verified: true)
    OmniAuth.config.mock_auth[:oidc] = OmniAuth::AuthHash.new(
      provider: "oidc", uid: "sub-1", info: {email: email, email_verified: verified}
    )
  end

  def sign_in_with_oidc
    post user_oidc_omniauth_authorize_path
    follow_redirect!
  end

  test "sign-in page offers the configured button next to the password form" do
    Settings.oidc.button_label = "Sign in with Example"

    get new_user_session_path

    assert_response :success
    assert_select "form[action='#{user_oidc_omniauth_authorize_path}'] button", "Sign in with Example"
    assert_select "input#user_password"
  end

  test "sign-in page is unchanged when OIDC is not configured" do
    Settings.oidc.issuer = nil

    get new_user_session_path

    assert_select "form[action='#{user_oidc_omniauth_authorize_path}']", count: 0
    assert_select "input#user_password"
  end

  test "first sign-in creates the account and signs it in" do
    mock_identity("newcomer@example.org")

    assert_difference("User.count", 1) { sign_in_with_oidc }

    assert_redirected_to root_path
    follow_redirect!
    assert_response :success
    assert_equal "newcomer@example.org", controller.current_user.email
  end

  test "listed email becomes administrator" do
    Settings.oidc.admin_emails = "newcomer@example.org"
    mock_identity("newcomer@example.org")

    sign_in_with_oidc

    assert User.find_by!(email: "newcomer@example.org").admin?
  end

  test "unverified email is refused" do
    mock_identity("luca@example.org", verified: false)

    assert_no_difference("User.count") { sign_in_with_oidc }

    assert_redirected_to new_user_session_path
    follow_redirect!
    assert_nil controller.current_user
  end

  test "callback code and state are filtered from logs" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)

    assert_equal({"code" => "[FILTERED]", "state" => "[FILTERED]"}, filter.filter("code" => "c", "state" => "s"))
  end

  test "sign-in request must be a POST" do
    get user_oidc_omniauth_authorize_path

    assert_response :not_found
  end

  test "OIDC-only mode hides and rejects password sign-in" do
    Settings.oidc.only = true

    get new_user_session_path
    assert_select "input#user_password", count: 0
    assert_select "form[action='#{user_oidc_omniauth_authorize_path}']"

    post user_session_path, params: {user: {email: "luca@example.org", password: "password12345"}}
    assert_response :not_found
  end

  test "first run setup is skipped when OIDC provides administrators" do
    User.destroy_all
    assert FirstRunBootCode.needed?

    Settings.oidc.admin_emails = "boss@example.org"
    assert_not FirstRunBootCode.needed?

    Settings.oidc.admin_emails = nil
    Settings.oidc.only = true
    assert_not FirstRunBootCode.needed?
  end

  test "first administrator signs in on an empty database" do
    User.destroy_all
    Settings.oidc.admin_emails = "boss@example.org"
    mock_identity("boss@example.org")

    sign_in_with_oidc

    assert_redirected_to root_path
    assert User.find_by!(email: "boss@example.org").admin?
  end
end
