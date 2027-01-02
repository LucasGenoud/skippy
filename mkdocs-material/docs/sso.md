# Single sign-on

With single sign-on, people use the account of another service to sign in to
Skippy. Skippy works with one OpenID Connect provider, such as Authentik,
Authelia, Keycloak, Pocket ID, Google or Microsoft Entra ID.

## Set up single sign-on

1. Set [`PUBLIC_URL`](domain.md#set-the-public-address).

2. At your provider, create a confidential client. Use this redirect URI, with
   your own domain name:

    ```text
    https://notes.example.com/api/auth/sso/callback
    ```

3. Add the data from the provider to the `server` service:

    ```yaml
    services:
      server:
        environment:
          PUBLIC_URL: https://notes.example.com
          OIDC_ISSUER: https://auth.example.com
          OIDC_CLIENT_ID: skippy
          OIDC_CLIENT_SECRET: your-client-secret
          OIDC_NAME: Authentik
    ```

4. Apply the change:

    ```sh
    docker compose up -d
    ```

The sign-in page then shows a **Continue with Authentik** button. `OIDC_NAME`
sets the name on the button.

## Turn off passwords

First make sure that single sign-on works. Then add this variable to permit only
single sign-on:

```yaml
      PASSWORD_LOGIN: "false"
```

This also stops registration with a password.

## How Skippy finds the account

| Situation | Result |
| --- | --- |
| No account uses the email address | Skippy creates an account. |
| An account uses the address, and the provider verified it | Skippy connects the two accounts. |
| An account uses the address, but the provider did not verify it | Skippy refuses the sign-in. |

!!! note "When Skippy connects an account"

    Skippy removes the password of the account. It also signs the account out
    on all other devices and revokes its access tokens.

After the first sign-in, Skippy uses the user ID from the provider. If the email
address changes at the provider, the account stays the same.

An account that single sign-on creates has no password. Change its email address
at the provider.
