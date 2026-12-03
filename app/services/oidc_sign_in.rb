# frozen_string_literal: true

# Maps an OpenID Connect identity to a local account by email address. Only an
# address the identity provider marks as verified can sign in to, or create, an
# account; admin rights follow Pwpush::Oidc.admin_emails when that list is set.
class OidcSignIn
  Result = Data.define(:user, :error)

  def self.call(auth)
    new(auth).call
  end

  def initialize(auth)
    info = auth&.info
    @email = info&.email.to_s.strip.downcase
    @email_verified = ActiveModel::Type::Boolean.new.cast(info&.email_verified) == true
  end

  def call
    return Result.new(user: nil, error: :unverified_email) unless @email.present? && @email_verified

    user = User.find_by(email: @email) || create_user
    return Result.new(user: nil, error: :invalid_account) unless user.persisted?

    sync_admin(user)
    Result.new(user: user, error: nil)
  end

  private

  def create_user
    user = User.new(email: @email, password: Devise.friendly_token(32), admin: listed_admin?)
    user.skip_confirmation! if user.respond_to?(:skip_confirmation!)
    user.save
    user
  end

  # admin is attr_readonly, so later changes bypass the model like bin/promote_to_admin.
  def sync_admin(user)
    return if Pwpush::Oidc.admin_emails.empty?
    return if user.admin? == listed_admin?

    User.where(id: user.id).update_all(admin: listed_admin?)
    user.reload
  end

  def listed_admin?
    Pwpush::Oidc.admin_emails.include?(@email)
  end
end
