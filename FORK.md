# Fork maintenance

This repository is a fork of
[pglombardo/PasswordPusher](https://github.com/pglombardo/PasswordPusher) that adds
OpenID Connect sign-in ([OIDC.md](OIDC.md)).

## Layout

- `master` mirrors upstream `master` and carries no changes.
- `oidc/vX.Y.Z` holds the patch on top of the upstream release tag `vX.Y.Z`, in a
  few commits. Each upstream release gets a new branch, so published branches and
  tags are never rewritten.
- `oidc-vX.Y.Z-N` tags publish `ghcr.io/<owner>/pwpush-oidc:X.Y.Z-N` through
  `.github/workflows/oidc-image.yml`. `N` starts at 1 and grows with each patch
  revision on the same upstream release.

The patch adds new files where it can. It touches these upstream files:
`Gemfile`, `Gemfile.lock`, `app/models/user.rb`, `config/routes/users.rb`,
`app/controllers/users/sessions_controller.rb`, `app/services/first_run_boot_code.rb`,
`app/views/devise/sessions/new.html.erb`, `app/views/devise/shared/_links.html.erb`,
`config/initializers/session_store.rb`, `config/settings/test.yml` and
`test/initializers/session_store_test.rb`.

## Moving the patch to a new upstream release

```sh
git fetch upstream --tags
git switch master && git merge --ff-only upstream/master && git push origin master
git switch -c oidc/vNEW oidc/vOLD
git rebase --onto vNEW vOLD
```

On a `Gemfile.lock` conflict take the upstream file and lock again with the bundler
version named under `BUNDLED WITH`, so only the OIDC gems are added:

```sh
git checkout vNEW -- Gemfile.lock
bundle _<BUNDLED WITH version>_ lock
git add Gemfile.lock
git rebase --continue
```

Check that `omniauth_openid_connect` is still the latest release, then run the full
upstream gate (`config/ci.rb`) and the OIDC tests:

```sh
bin/rails test test/unit/pwpush/oidc_test.rb test/unit/oidc_sign_in_test.rb test/integration/oidc_sign_in_test.rb
```

Publish the branch and the image:

```sh
git push origin oidc/vNEW
git tag -s oidc-vNEW-1 -m "OIDC sign-in on vNEW"
git push origin oidc-vNEW-1
```
