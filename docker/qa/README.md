# Environment: QA

A throw-away LinID stack built from the working tree, for Twake QA or a developer: the services of the E2E environment
(PostgreSQL, OPA, LemonLDAP::NG as OIDC provider, lin-pulsar, api, sync-api, ui), with its env files, its templates and
its seed, under the compose project `linid-qa` and on ports of its own, published on 127.0.0.1 only. Superset is not
part of it.

> ⚠️ Not for production: the configuration comes from the E2E environment, with hard-coded, public secrets and test
> accounts.

## Prerequisites

- [Task](https://taskfile.dev), Docker with Compose v2 (`docker compose up --wait`) and BuildKit;
- `openssl`, `envsubst` (gettext) and `keytool` (a Java 25 JDK), used by `task setup:qa` to generate the certificates
  and render the configuration, as for the other environments.

Maven and pnpm run in the image builds: their dependencies are kept in BuildKit caches, so a rebuild is fast.

## Quick Start

```bash
task setup:qa   # certificates, configuration, api, sync-api and ui images; again when the code changes
task start:qa   # waits until every service is healthy and the seed is done
task stop:qa    # deletes the containers and the volumes, so the next start has fresh data
```

`task start:qa` refuses to start before `task setup:qa`: Docker would create each missing file as a directory owned by
root. It stops at the first service which exits or turns unhealthy, and prints its state and its last logs. The full
output of Docker Compose is in `/tmp/linid-qa-docker.log`.

## Services

| Service                      | URL                              | Description                    |
| ---------------------------- | -------------------------------- | ------------------------------ |
| ui                           | https://linid.localtest.me:19320 | UI and OIDC portal (`/auth`)   |
| api                          | https://localhost:19321          | API, health `/actuator/health` |
| sync-api                     | https://localhost:19322          | sync-api (mutual TLS)          |
| db, init-db, opa, lin-pulsar | (internal network)               | Same as the E2E environment    |
| auth                         | (internal network)               | LemonLDAP::NG, under `/auth`   |

Accounts: `admin`, `user1`, `user2`, `norole`, `noaccount`, all with the password `password`, and the rest of the E2E
seed (applications, groups...). The certificates are signed by the local CA of `docker/certs`, for the names
`linid.localtest.me` and `localhost` but not for `127.0.0.1`: trust `docker/certs/ca.crt` (see the
[certificates guide](../../docs/configuration/certificates.md)) or ignore HTTPS errors.

LemonLDAP::NG is not published: to look into a service, use `docker compose -p linid-qa logs <service>` or
`docker compose -p linid-qa exec <service> sh`.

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

## Generated files and images

- `task setup:qa` writes the certificates and keys in `resources/` and the rendered configuration in `resources/local/`,
  all ignored by git. They stay there after `task stop:qa`, and are replaced by the next `task setup:qa`.
- Like every `setup` task, it also replaces `api/src/main/resources/keystore.p12`, built into the API image.
- The images are those of the other environments (`linid-identity-manager-api`, `-sync-api`, `-ui`): `task setup:qa`
  rebuilds them from the working tree, for the E2E environment as well.
- The image builds use the default BuildKit network. On a machine where it stalls (MTU, IPv6), `DOCKER_BUILD_NETWORK=host
  task setup:qa` builds on the host network instead, which also opens the services of the machine to every build step:
  use it only as a workaround.

## Limits

- One QA stack at a time: the compose project, the generated files and the images are shared.
- The ports are set in `env/qa.env`. `UI_PORT` is part of the public address: change it together with `UI_HTTP_PORT`,
  the `LEMONLDAP_*_URL` and `AUTH_*_URI` values, then run `task setup:qa` again; the browser rule of Twake QA changes
  with it.
- Superset (dashboards) is not part of the stack.
