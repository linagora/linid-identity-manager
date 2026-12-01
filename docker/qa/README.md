# Environment: QA

A throw-away LinID stack built from the working tree, for Twake QA or a developer: the services of the E2E environment
(PostgreSQL, OPA, LemonLDAP::NG as OIDC provider, lin-pulsar, api, sync-api, ui), with its env files, its templates and
its seed, under the compose project `linid-qa` and on ports of its own, published on 127.0.0.1 only. Superset is not
part of it.

> ⚠️ Not for production: the configuration comes from the E2E environment, with hard-coded, public secrets and test
> accounts.

## Quick Start

```bash
task setup:qa   # certificates, configuration, api, sync-api and ui images; again when the code changes
task start:qa
task stop:qa    # deletes the containers and the volumes
```

## Services

| Service                     | URL                                | Description                    |
| --------------------------- | ---------------------------------- | ------------------------------ |
| ui                          | https://linid.localtest.me:19320   | UI and OIDC portal (`/auth`)   |
| api                         | https://127.0.0.1:19321            | API, health `/actuator/health` |
| sync-api                    | https://127.0.0.1:19322            | sync-api (mutual TLS)          |
| auth                        | http://127.0.0.1:19323             | LemonLDAP::NG, debugging only  |
| db, init-db, opa, lin-pulsar | (internal network)                | Same as the E2E environment    |

Accounts: `admin`, `user1`, `user2`, `noaccount`, all with the password `password`. The certificates come from the
local CA of `docker/certs`, so the browser must ignore HTTPS errors.

## Host names

The OIDC login embeds the public address (issuer, redirect URIs, Secure cookies), and the browser, the UI server and the
API all use it: `https://linid.localtest.me:19320`, set in `env/qa.env`.

- developer's browser: `localtest.me` resolves to 127.0.0.1 on the public DNS, the UI is published there;
- container browser of Twake QA, on the network `linid-qa_default`: the `ui` service carries `linid.localtest.me` as a
  network alias, so it resolves anyway; to be explicit, `--host-resolver-rules=MAP linid.localtest.me:19320 ui:19320`,
  with ignore-https-errors;
- the API and the UI server reach the issuer through the same alias, which is why the UI server listens on 19320
  (`UI_HTTP_PORT`) inside its container too.

For Twake QA: `app_url: https://linid.localtest.me:19320`, `browser_args`
`--host-resolver-rules=MAP linid.localtest.me:19320 ui:19320`, network `linid-qa_default`.
