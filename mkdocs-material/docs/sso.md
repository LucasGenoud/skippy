# Single sign-on

Skippy can sign people in through one OpenID Connect provider, such as
Authentik, Authelia, Keycloak, Pocket ID, Google, or Microsoft Entra ID.

1. Set `PUBLIC_URL`. Single sign-on needs it.
2. At the provider, create a confidential client with this redirect URI:
   `https://notes.example.com/api/auth/sso/callback`, using your `PUBLIC_URL`.
3. Put the provider's issuer URL, the client ID, and the client secret in
   `OIDC_ISSUER`, `OIDC_CLIENT_ID`, and `OIDC_CLIENT_SECRET`, then start Skippy
   again.

The other variables are in
[Configuration](configuration.md#address-and-sign-in).

The sign-in screen then shows a "Continue with" button, in the web app and in
the apps.

## How accounts are matched

- The first sign-in creates an account with the name and email the provider
  shares.
- If an account already uses that email, Skippy signs into it only when the
  provider marks the email as verified. Linking them removes the account's
  password and signs it out everywhere else, including access tokens.
- After the first sign-in, the account follows the provider's user ID, so a
  changed email at the provider keeps the same account.
- An account created by single sign-on has no password. Its email is managed
  at the provider.

## Turn off passwords

Set `PASSWORD_LOGIN=false` to make single sign-on the only way in. Skippy
refuses to start with password sign-in off and no provider set.
