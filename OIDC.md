# OpenID Connect sign-in

This fork adds sign-in with any OpenID Connect provider (Dex, Keycloak, Authentik,
Google, Entra ID and others). It is off unless `PWP__OIDC__ISSUER` is set; without
the variables below the application behaves exactly like upstream.

## Settings

| Variable | Required | Meaning |
|---|---|---|
| `PWP__OIDC__ISSUER` | yes | Issuer URL. Endpoints and signing keys come from its `/.well-known/openid-configuration`. |
| `PWP__OIDC__CLIENT_ID` | yes | Client ID registered at the provider. |
| `PWP__OIDC__CLIENT_SECRET` | no | Client secret, sent with HTTP Basic authentication. Leave it unset for a public client: the code exchange is then protected by PKCE alone. PKCE is used in both cases. |
| `PWP__OIDC__REDIRECT_URI` | no | Callback URL registered at the provider. Defaults to `PWP__OVERRIDE_BASE_URL` followed by `/users/auth/oidc/callback`; one of the two must be set. |
| `PWP__OIDC__BUTTON_LABEL` | no | Text of the sign-in button. Default: `Sign in with SSO`. |
| `PWP__OIDC__SCOPE` | no | Space-separated scopes. Default: `openid email profile`. |
| `PWP__OIDC__ADMIN_EMAILS` | no | Comma-separated email addresses of administrators. When set, every OIDC sign-in grants or removes admin rights to match the list. When unset, new accounts are not administrators and existing rights are left alone. |
| `PWP__OIDC__ONLY` | no | `true` makes OIDC the only way to sign in: the password form is hidden, password sign-in returns 404 and sign-up is disabled. Default: `false`. |

The first-run setup, which creates a local administrator on an empty database, is
skipped when `PWP__OIDC__ADMIN_EMAILS` is set or `PWP__OIDC__ONLY` is `true`. With
OIDC only and no admin list, promote an administrator with `bin/promote_to_admin`.

The application refuses to boot when `PWP__OIDC__ISSUER` is set but the client ID or
the redirect URI is missing.

With `PWP__SECURE_COOKIES=true` the session cookie is `SameSite=Lax` instead of
`Strict` while OIDC is enabled: the provider returns the browser to the callback with
a cross-site navigation, and a `Strict` cookie would not reach it.

## Provider setup

Register a client with the redirect URI
`https://<your host>/users/auth/oidc/callback` and allow the scopes `openid` and
`email`. The provider must return the `email` and `email_verified` claims, in the ID
token or from the userinfo endpoint.

## Accounts

- An account is matched by email address. Sign-in is refused unless the provider
  marks the address as verified, so an unverified address can neither create an
  account nor reach an existing one.
- The first sign-in with a new address creates the account. The address must pass
  `PWP__SIGNUP_EMAIL_REGEXP`, like any other account, so the same setting limits
  which domains can sign in.
- An existing account with the same email, created with a password, is signed in
  as that account.
- Two-factor authentication configured in Password Pusher is not asked again after
  an OIDC sign-in; multi-factor policy belongs to the provider.
- No database changes: identities are tied to the email address only. A provider
  that lets users change their email to an address of someone else must not be used.

## Public gateway

The public gateway (`PWP_PUBLIC_GATEWAY`) never offers OIDC sign-in, so the upstream
`pwpush-public-gateway` image keeps working with the same database.
