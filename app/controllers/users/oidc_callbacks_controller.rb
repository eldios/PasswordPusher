# frozen_string_literal: true

class Users::OidcCallbacksController < Devise::OmniauthCallbacksController
  FAILURE_REASONS = {
    unverified_email: "the identity provider did not return a verified email address",
    invalid_account: "no account can be created for this email address"
  }.freeze

  def oidc
    result = OidcSignIn.call(request.env["omniauth.auth"])

    if result.user
      set_flash_message(:notice, :success, kind: "SSO") if is_navigational_format?
      sign_in_and_redirect result.user, event: :authentication
    else
      Rails.logger.info("OIDC sign-in refused: #{result.error}")
      set_flash_message(:alert, :failure, kind: "SSO", reason: FAILURE_REASONS.fetch(result.error))
      redirect_to new_user_session_path
    end
  end
end
