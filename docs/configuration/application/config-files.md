# Application Configuration

## 🎯 Purpose

This guide explains how to configure **LinId Identity Manager**.

LinId uses **service-specific environment files** for its configuration. Each service has its own `.env` file containing the environment variables required by that service.

The demo environment uses the following configuration files:

* `api.env`: LinId API configuration
* `sync-api.env`: LinId Sync API configuration (dev and E2E environments only)
* `cert.env`: SSL/TLS configuration
* `db.env`: PostgreSQL configuration
* `lemon.env`: LemonLDAP::NG configuration
* `demo.env`: Demo environment configuration
* `superset.env`: Apache Superset™ configuration

> ⚠️ Do **not commit secrets** to version control.

> ⚠️ The values below are the **development values** of the Docker environments. The secrets they contain, including
> the LemonLDAP::NG ones, are public: replace them before any real deployment, see
> [authentication/oidc](../authentication/oidc.md).

---

## 🧩 Environment Variables

### LinId API — `api.env`

> 🚨 **Important: `DATABASE_ADMIN_USER` needs elevated PostgreSQL privileges.**
> It runs the Flyway migrations of LinId backend, which create the `linid_audit_trigger_role` role when it does not
> exist, give it the audit functions and grant it `CREATE` on the `public` schema: without the required privileges,
> they fail at startup. It must be a superuser, or own the database and either have `CREATEROLE` with
> `createrole_self_grant` set to `set, inherit`, or be a member of a `linid_audit_trigger_role` created beforehand. See
> the [database prerequisites](../../installation/prerequisites.md#1%EF%B8%8F%E2%83%A3-database) for the PostgreSQL
> roles and the privileges they need.

```text
################################################################################
#                             LINID-IM-API CONFIGURATION                       #
################################################################################

# PostgreSQL database host
DATABASE_HOST=db

# PostgreSQL database port
DATABASE_PORT=5432

# PostgreSQL database administrator username
DATABASE_ADMIN_USER=admin

# PostgreSQL database administrator password
DATABASE_ADMIN_PASSWORD=password

# Name of the database
DATABASE_NAME=linid

# Database username
DATABASE_USER=linid_user

# Database password
DATABASE_PASSWORD=password

# Enable or disable Swagger UI
SWAGGER_ENABLED=true

# Logging level (DEBUG, INFO, WARN, ERROR)
LOGGING_LEVEL=INFO

# OIDC issuer URI; must match the "iss" claim in JWTs
AUTH_ISSUER_URI=https://ui/auth

# JWK Set URI; direct HTTPS access to LemonLDAP::NG for fetching public keys
AUTH_JWK_SET_URI=https://ui/auth/oauth2/jwks

# Expected "aud" claim of the access tokens; must match the API audience declared in LemonLDAP
# (oidcRPMetaDataOptionsAdditionalAudiences), distinct from the OIDC client ID
AUTH_AUDIENCE=linid-im-api

# JOSE "typ" header required on access tokens (default: at+jwt)
# Only needed if the OIDC provider issues another type
# Leave the variable unset to use the default: an empty value is not the default and rejects every token
AUTH_JWT_EXPECTED_TYPE=at+jwt

# external_id (JWT "sub" claim) of the account declared SUPER_ADMIN, which gets every right and must already exist
# Unset by default: remove the variable then restart the API to take the role away
LINID_SUPER_ADMIN_SUB=superadmin

# Path to SSL/TLS key store
SSL_KEY_STORE=classpath:keystore.p12

# Password for the individual SSL key within the key store
SSL_KEY_PASSWORD=password

# Path to SSL/TLS trust store
SSL_TRUSTSTORE_PATH=file:/etc/ssl/truststore.jks

# Password for accessing the SSL/TLS trust store
SSL_TRUSTSTORE_PASSWORD=password

# Path to client-specific Flyway migrations
CLIENT_DATABASE_MIGRATION_PATH=filesystem:docker/dev/resources/db-client

# Schema name for client-specific Flyway migrations
# CLIENT_DATABASE_SCHEMA=public

# Path to an external configuration file
EXTERNAL_CONFIGURATION=/app/extra-configuration.yaml

# Base URL of the OPA server used by the API to publish application policies
OPA_SERVER_URL=http://opa:8181

# Base URL of the Apache Superset server
SUPERSET_URL=https://superset:8443

# Superset username used by the API to authenticate
SUPERSET_USERNAME=superset

# Superset password used by the API to authenticate
SUPERSET_PASSWORD=password

# Path to the Superset Row Level Security (RLS) configuration file
SUPERSET_RLS_CONFIG=/app/superset.yaml

# Caffeine cache spec for the Superset access token (single entry, renewed
# before Superset's JWT_ACCESS_TOKEN_EXPIRES to avoid using an expired token)
# SUPERSET_CACHE_OPTION=maximumSize=1,expireAfterWrite=55m,recordStats

# Base URL of sync-api, called with mutual TLS
SYNC_API_URL=https://sync-api:8443

# Connection timeout to sync-api
SYNC_API_CONNECT_TIMEOUT=5s

# Read timeout of sync-api
SYNC_API_READ_TIMEOUT=10s

# PKCS12 keystore of the client certificate presented to sync-api
SYNC_API_CLIENT_KEY_STORE=file:/etc/ssl/api-client-keystore.p12

# Password of the client keystore and of its key
SYNC_API_CLIENT_KEY_PASSWORD=password

# Root directory of the avatar images, shared with the front-end web server that serves them
AVATAR_LOCATION=/app/avatars

# Only allowed avatar file extension
AVATAR_EXTENSION=png

# Maximum allowed avatar file size, in MB
AVATAR_MAX_SIZE=10

# Compression quality of the re-encoded JPEG avatars, only used when AVATAR_EXTENSION is a JPEG one
AVATAR_JPEG_QUALITY=0.9

# Maximum width times height of the uploaded avatar images, checked before decoding
AVATAR_MAX_PIXELS=16000000

# Read the secrets from OpenBao, see "Secrets — OpenBao" below
# VAULT_ENABLED=false
# VAULT_URI=https://openbao:8200
# VAULT_AUTHENTICATION=TOKEN
# VAULT_TOKEN=
# VAULT_APPLICATION_NAME=linid-api
# VAULT_KV_BACKEND=secret
```

---

### 🔄 LinId Sync API — `sync-api.env`

Used by the dev and E2E environments only: the demo does not run `sync-api`.

```text
################################################################################
#                             LINID-SYNC-API CONFIGURATION                     #
################################################################################

# PostgreSQL database host
DATABASE_HOST=db

# PostgreSQL database port
DATABASE_PORT=5432

# PostgreSQL database administrator username
DATABASE_ADMIN_USER=admin

# PostgreSQL database administrator password
DATABASE_ADMIN_PASSWORD=password

# Name of the database
DATABASE_NAME=sync_api

# Database username
DATABASE_USER=sync_api_user

# Database password
DATABASE_PASSWORD=password

# PostgreSQL host of the linid-api database
LINID_DATABASE_HOST=db

# PostgreSQL port of the linid-api database
LINID_DATABASE_PORT=5432

# Name of the linid-api database
LINID_DATABASE_NAME=linid

# Username of sync-api in the linid-api database
LINID_DATABASE_USER=sync_api_linid_user

# Password of sync-api in the linid-api database
LINID_DATABASE_PASSWORD=password

# Maximum number of connections to the linid-api database (default: 5)
# LINID_DATABASE_MAX_POOL_SIZE=5

# act_id of the technical account of sync-api, author of its writes
SYNC_TECHNICAL_ACCOUNT_ID=00000000-0000-4000-8000-00000000a012

# Identifier of the instance (default: the host name)
# SYNC_INSTANCE_ID=sync-api-1

# Path to SSL/TLS key store
SSL_KEY_STORE=file:/etc/ssl/keystore.p12

# Type of the SSL/TLS key store (PKCS12 or JKS)
SSL_KEY_STORE_TYPE=PKCS12

# Password for the individual SSL key within the key store
SSL_KEY_PASSWORD=password

# Path to SSL/TLS trust store
SSL_TRUSTSTORE_PATH=file:/etc/ssl/truststore.jks

# Password for accessing the SSL/TLS trust store
SSL_TRUSTSTORE_PASSWORD=password

# Path to the trust store validating the client certificate of linid-api
SSL_CLIENT_TRUSTSTORE_PATH=file:/etc/ssl/truststore.jks

# Password for accessing the client trust store (default: SSL_TRUSTSTORE_PASSWORD)
# SSL_CLIENT_TRUSTSTORE_PASSWORD=password

# Subject of the only accepted client certificate, the one of linid-api
SYNC_ALLOWED_CLIENT=CN=linid-api

# Schedule of the synchronization cycle, as a Spring cron expression, in UTC
SYNC_CRON="0 0 2 * * *"

# Number of accounts per chunk of the payload build (default: 500)
# SYNC_PAYLOAD_CHUNK_SIZE=500

# Number of account and application pairs per chunk of the rights computation (default: 100)
# SYNC_COMPUTE_CHUNK_SIZE=100

# Number of inserts or updates sent together to the linid-api database (default: 50)
# SYNC_JDBC_BATCH_SIZE=50

# Maximum wait for the accounts locked by another processing (default: 30m)
# SYNC_LOCK_TIMEOUT=30m

# Base URL of the OPA server used by sync-api to evaluate the application policies
OPA_SERVER_URL=http://opa:8181

# Path of the result of an application policy, {code} being the application code
OPA_EVALUATION_PATH=/v1/data/authz/{code}/result

# Connection timeout to the OPA server
OPA_CONNECT_TIMEOUT=5s

# Read timeout of the OPA server
OPA_READ_TIMEOUT=10s

# Path to the external configuration file, holding the sync-data section
EXTERNAL_CONFIGURATION=/app/sync-config.yaml

# Enable or disable Swagger UI
SWAGGER_ENABLED=true

# Logging level (DEBUG, INFO, WARN, ERROR)
LOGGING_LEVEL=INFO

# Read the secrets from OpenBao, see "Secrets — OpenBao" below
# VAULT_ENABLED=false
# VAULT_URI=https://openbao:8200
# VAULT_AUTHENTICATION=TOKEN
# VAULT_TOKEN=
# VAULT_APPLICATION_NAME=linid-sync-api
# VAULT_KV_BACKEND=secret
```

---

### 🔒 SSL/TLS — `cert.env`

```text
################################################################################
#                             SSL CERTIFICATE CONFIGURATION                    #
################################################################################

# Password used to access the SSL/TLS trust store
SSL_TRUSTSTORE_PASSWORD=password

# Password used to access the private key stored in the SSL/TLS key store
SSL_KEY_PASSWORD=password
```

---

### 🗄️ PostgreSQL — `db.env`

```text
################################################################################
#                              POSTGRES CONFIGURATION                          #
################################################################################

# PostgreSQL database administrator username
POSTGRES_USER=admin

# PostgreSQL database administrator password
POSTGRES_PASSWORD=password

# Default PostgreSQL database created during container initialization
POSTGRES_DB=postgres

# PostgreSQL database host
DATABASE_HOST=db

# PostgreSQL database port
DATABASE_PORT=5432

# Database name used by LinId
LINID_DATABASE_NAME=linid

# Database name used by LemonLDAP::NG
LEMONLDAP_DATABASE_NAME=lemon

# Database name used by Apache Superset for its metadata
SUPERSET_DATABASE_NAME=superset

# Database name used as the analytical DataLake for dashboard data
DATALAKE_DATABASE_NAME=datalake
```

---

### 🔐 LemonLDAP::NG — `lemon.env`

These variables configure the pre-configured LemonLDAP::NG of the Docker environments, which is for development only
(see [authentication/oidc](../authentication/oidc.md)).

```text
################################################################################
#                             LEMONLDAP CONFIGURATION                          #
################################################################################

# PostgreSQL administrator username used to initialize the LemonLDAP::NG database
LEMONLDAP_DATABASE_ADMIN_USER=admin

# PostgreSQL administrator password used to initialize the LemonLDAP::NG database
LEMONLDAP_DATABASE_ADMIN_PASSWORD=password

# Name of the database used by LemonLDAP::NG
LEMONLDAP_DATABASE_NAME=lemon

# PostgreSQL username used by LemonLDAP::NG to connect to its database
LEMONLDAP_DATABASE_USER=lemon_user

# PostgreSQL password used by LemonLDAP::NG to connect to its database
LEMONLDAP_DATABASE_PASSWORD=password

# Shared secret used by the /checkstate endpoint
LEMONLDAP_CHECKSTATE_SECRET=checkstate-secret
```

---

### 📊 Apache Superset™ — `superset.env`

```text
################################################################################
#                              SUPERSET CONFIGURATION                          #
################################################################################

# PostgreSQL database host used by Apache Superset
DATABASE_HOST=db

# PostgreSQL database port
DATABASE_PORT=5432

# Name of the PostgreSQL database used by Apache Superset for its metadata
DATABASE_NAME=superset

# PostgreSQL username used by Apache Superset
DATABASE_USER=superset_user

# PostgreSQL password used by Apache Superset
DATABASE_PASSWORD=password

# Path to the Apache Superset configuration file
SUPERSET_CONFIG_PATH=/app/pythonpath/superset_config.py

# SQLAlchemy connection URI for the Apache Superset metadata database
SUPERSET_DATABASE_URI=postgresql+psycopg2://superset_user:password@db:5432/superset

# Secret key used by Apache Superset for application and session security
SUPERSET_SECRET_KEY=super-secret-key

# Apache Superset administrator username
SUPERSET_ADMIN_USER=superset

# Apache Superset administrator email address
SUPERSET_ADMIN_EMAIL=admin@example.com

# Apache Superset administrator password
SUPERSET_ADMIN_PASSWORD=password

# Username of the service account used to generate Superset guest tokens
SUPERSET_BROKER_USERNAME=broker

# Email address of the Superset guest token issuer service account
SUPERSET_BROKER_EMAIL=broker@example.com

# Password of the Superset guest token issuer service account
SUPERSET_BROKER_PASSWORD=password

# Internal URL used by other services to communicate with Apache Superset
SUPERSET_URL=https://superset:8443

# Slug of the dashboard to import and configure for embedding
DASHBOARD_SLUG=USER_LOG_DASHBOARD

# Name of the PostgreSQL database containing analytical DataLake data
DATALAKE_DATABASE_NAME=datalake

# PostgreSQL username used by Superset to access the DataLake database
DATALAKE_DATABASE_USER=datalake_user

# PostgreSQL password used by Superset to access the DataLake database
DATALAKE_DATABASE_PASSWORD=password

# Public URL of the application allowed to embed Superset dashboards
APPLICATION_URL=https://localhost:9000
```

---

### 🧪 Demo — `demo.env`

```text
################################################################################
#                             DEMO CONFIGURATION                              #
################################################################################

# Name of environment used
ENV=demo

# Directory containing the LemonLDAP::NG configuration
CONFIG_DIR=local

# Public hostname used by the LemonLDAP::NG portal
PORTAL_HOSTNAME=linid.localtest.me

# Single Sign-On domain managed by LemonLDAP::NG
SSODOMAIN=linid.localtest.me

# Target environment
ENVIRONMENT=LOCAL_E2E

# Path to Cucumber feature files used for E2E tests
CYPRESS_FEATURES_PATH=/app/features

# Base URL of the Frontend to be tested in E2E scenarios
E2E_FRONT_URL=https://linid.localtest.me:9000

# Base URL of the API to be tested in E2E scenarios
E2E_API_URL=https://localhost:8443

# Base URL of the Auth server to be tested in E2E scenarios
E2E_AUTH_URL=https://linid.localtest.me:9000/auth

# Basic Auth encoding: "linid-im-client:linid-im-secret" → Base64, must match OIDC_CLIENT_SECRET
E2E_AUTH_TOKEN=Basic bGluaWQtaW0tY2xpZW50OmxpbmlkLWltLXNlY3JldA==

# PostgreSQL database host
E2E_DATABASE_HOST=localhost

# PostgreSQL database port
E2E_DATABASE_PORT=5432

# PostgreSQL database administrator username
E2E_DATABASE_ADMIN_USER=admin

# PostgreSQL database administrator password
E2E_DATABASE_ADMIN_PASSWORD=password

# Name of the database
E2E_DATABASE_NAME=linid

# Username of sync-api in the database, the LINID_DATABASE_USER of sync-api.env
E2E_DATABASE_SYNC_API_USER=sync_api_linid_user

# Password of sync-api in the database, the LINID_DATABASE_PASSWORD of sync-api.env
E2E_DATABASE_SYNC_API_PASSWORD=password

# Timezone for the application
TZ=Europe/Paris

# Hostname for the LemonLDAP::NG portal, used in OIDC configuration
LEMONLDAP_PORTAL_HOSTNAME=linid.localtest.me

# Domain of the LemonLDAP portal
LEMONLDAP_SSO_DOMAIN=linid.localtest.me

# Redirect URL after LemonLDAP authentication
LEMONLDAP_REDIRECT_URL=https://linid.localtest.me:9000

# Full URL of the LemonLDAP portal
LEMONLDAP_PORTAL_URL=https://linid.localtest.me:9000/auth

# PostgreSQL administrator username used to initialize the LemonLDAP::NG database
LEMONLDAP_DATABASE_ADMIN_USER=admin

# PostgreSQL administrator password used to initialize the LemonLDAP::NG database
LEMONLDAP_DATABASE_ADMIN_PASSWORD=password

# Name of the database used by LemonLDAP::NG
LEMONLDAP_DATABASE_NAME=lemon

# PostgreSQL username used by LemonLDAP::NG
LEMONLDAP_DATABASE_USER=lemon_user

# PostgreSQL password used by LemonLDAP::NG
LEMONLDAP_DATABASE_PASSWORD=password

# Secret of the OIDC client of the UI server, shared by LemonLDAP::NG and the UI server
OIDC_CLIENT_SECRET=linid-im-secret

# OIDC issuer URI; Spring Security uses this to discover configuration and validate JWTs
AUTH_ISSUER_URI=https://linid.localtest.me:9000/auth

# JWK Set URI; direct HTTP access to LemonLDAP::NG for fetching public keys
AUTH_JWK_SET_URI=https://linid.localtest.me:9000/auth/oauth2/jwks

# Expected "aud" claim of the access tokens; must match the API audience declared in LemonLDAP
# (oidcRPMetaDataOptionsAdditionalAudiences), distinct from the OIDC client ID
AUTH_AUDIENCE=linid-im-api

# JOSE "typ" header required on access tokens (default: at+jwt)
# Only needed if the OIDC provider issues another type
# Leave the variable unset to use the default: an empty value is not the default and rejects every token
AUTH_JWT_EXPECTED_TYPE=at+jwt

# external_id (JWT "sub" claim) of the account declared SUPER_ADMIN, which gets every right and must already exist
# Unset by default: remove the variable then restart the API to take the role away
# LINID_SUPER_ADMIN_SUB=admin
```

---

## ⚙️ Overriding YAML Configuration

LinId ships with a default `application.yml` in the classpath.

You can **override any configuration** by pointing to an external YAML file:

```bash
export EXTERNAL_CONFIGURATION=/path/to/my-config.yml
```

For the demo environment, the API uses:

```text
EXTERNAL_CONFIGURATION=/app/extra-configuration.yaml
```

> This is optional and allows custom setups without modifying the packaged YAML.

---

## 🧾 Account Payloads — `sync-data`

`sync-api` builds the payload of each account, the `input` of the OPA policies (see
[advanced/policies](../../advanced/policies.md)), from the `sync-data` section of the file referenced by
`EXTERNAL_CONFIGURATION` (`docker/dev/resources/sync-config.yaml` in dev, `docker/e2e/resources/sync/sync-config.yaml`
in E2E):

| Key                                                | Default                | Description                                                                                                          |
| -------------------------------------------------- | ---------------------- | -------------------------------------------------------------------------------------------------------------------- |
| `sync-data.job.sources`                            | —                      | Sources read to build the payloads, by name                                                                          |
| `sync-data.job.sources.<source>.account-id-column` | `act_id`               | Column of the source holding the `act_id` of the account                                                             |
| `sync-data.job.mapping`                            | —                      | JSON template of the payload, whose values are Jinjava expressions                                                   |
| `sync-data.job.scopes.<scope>`                     | see `application.yaml` | JSON template of the claims added by a scope, see [Claims of the scopes](#-claims-of-the-scopes--sync-datajobscopes) |

```yaml
sync-data:
  job:
    sources:
      accounts:
        account-id-column: act_id
      account_payload_view:
        account-id-column: act_id
    mapping: |
      {
        "external_id": {{ accounts.external_id | tojson }},
        "firstname": {{ accounts.firstname | tojson }},
        "lastname": {{ accounts.lastname | tojson }},
        "email": {{ accounts.email | tojson }},
        "organizational_units": {{ account_payload_view.organizational_units | tojson }},
        "groups": {{ account_payload_view.groups | tojson }}
      }
```

Payload built for an account:

```json
{
  "external_id": "jdoe",
  "firstname": "John",
  "lastname": "Doe",
  "email": "jdoe@example.com",
  "organizational_units": ["Paris", "R&D"],
  "groups": ["DEV", "RND"]
}
```

* A source is a table or view of the LinId database, with at most one row per account, identified by an indexed `uuid`
  column (`account-id-column`). `LINID_DATABASE_USER` needs the `SELECT` grant on it.
* The source and column names match `[a-z_][a-z0-9_]*`.
* Each source is a variable of the template, holding the row of the account, empty when the account has none.
* A multi-valued attribute is a PostgreSQL array, sorted and without duplicates, so that an unchanged account keeps the
  same payload.
* Every value is inserted with the `tojson` filter, without quotes.
* The `mapping` provides the `external_id` and `email` keys, read by the claims template of the LINID application and
  by the default templates of the `openid` and `email` scopes, and the `firstname` and `lastname` keys, read by the
  default template of the `profile` scope.
* Only the changed payloads are written, in the `account_payloads` table.

👉 Errors and alerts: [advanced/sync-api](../../advanced/sync-api.md#-alerts)

---

## 🎫 Claims Template

For each account and each deployed application, `sync-api` evaluates the OPA policy of the application with the
payload of the account, then renders the claims of the application: the claims of each of its scopes, in the order of
its scopes (see [Claims of the scopes](#-claims-of-the-scopes--sync-datajobscopes)), then its specific claims template.
A later claim overrides an earlier one with the same name, so the specific template can override a standard claim. The
result is stored in the `computed_rights` table.

The templates of the scopes and the specific template are rendered with these variables:

| Variable  | Content                                                         |
| --------- | --------------------------------------------------------------- |
| `payload` | Payload of the account, built from the `mapping` of `sync-data` |
| `allow`   | `allow` returned by OPA, `true` or `false`                      |
| `roles`   | Roles returned by OPA, a sorted list of role names              |

Specific claims template of an application with the `openid`, `profile` and `email` scopes:

```jinja
{
  "roles": {{ roles | tojson }}
}
```

* As in the `mapping`, every value is inserted with the `tojson` filter, and the rendered text must be a JSON object.
* The specific template holds any claim: it is not checked against OpenID Connect, nor when the application is saved.
  An error only shows as a `pairError` alert.
* A specific claim rendered as `null` or as an empty string is left out, and does not override the claim of a scope with
  the same name. The members of a claim that is a JSON object are kept as rendered.
* A specific claim can only override `sub` with a string of at most 255 ASCII characters: any other value puts the pair
  in error.

---

## 🪪 Claims of the Scopes — `sync-data.job.scopes`

The scopes of an application are standard scopes of OpenID Connect Core 1.0 (5.4): `openid`, `profile`, `email`,
`address` and `phone`. Every application holds `openid`. Each scope adds the claims rendered from its template, set
once per deployment. The defaults of `sync-api`'s `application.yaml` read the keys of the payload `mapping` above. The
file of `EXTERNAL_CONFIGURATION` can override any of them, and the others keep their default.

```yaml
sync-data:
  job:
    scopes:
      openid: |
        { "sub": {{ payload.external_id | tojson }} }
      profile: |
        {
          "name": {{ ((payload.firstname or '') ~ ' ' ~ (payload.lastname or '')) | trim | tojson }},
          "given_name": {{ payload.firstname | tojson }},
          "family_name": {{ payload.lastname | tojson }}
        }
      email: |
        {% if payload.email %}{ "email": {{ payload.email | tojson }}, "email_verified": true }{% else %}{}{% endif %}
      address: |
        { "address": {{ payload.address | tojson }} }
      phone: |
        { "phone_number": {{ payload.phone_number | tojson }} }
```

The template of a scope may only give the claims of its scope (OpenID Connect Core 1.0, 5.4), each of its type (5.1):

| Scope     | Claims                                                                                                                                                                           | Type                                                                                                                           |
| --------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| `openid`  | `sub`, required                                                                                                                                                                  | string, at most 255 ASCII characters                                                                                           |
| `profile` | `name`, `family_name`, `given_name`, `middle_name`, `nickname`, `preferred_username`, `profile`, `picture`, `website`, `gender`, `birthdate`, `zoneinfo`, `locale`, `updated_at` | string; `updated_at`: number (seconds since the epoch)                                                                         |
| `email`   | `email`, `email_verified`                                                                                                                                                        | string; `email_verified`: boolean                                                                                              |
| `address` | `address`                                                                                                                                                                        | JSON object whose members are among `formatted`, `street_address`, `locality`, `region`, `postal_code`, `country`, all strings |
| `phone`   | `phone_number`, `phone_number_verified`                                                                                                                                          | string; `phone_number_verified`: boolean                                                                                       |

* A claim rendered as `null` or as an empty string is left out, and so is such a member of `address`; an `address`
  left without member is left out too. With the defaults, an account without email gets neither `email` nor
  `email_verified`, and a payload without `address` gives no `address` claim, not `"address": null`.
* `address` and `phone` read `payload.address`, a JSON object of the members above, and `payload.phone_number`: they
  give nothing until the `mapping` provides these keys.
* The default `email_verified: true` asserts that the email addresses held by LinId are verified: a deployment that
  does not verify them sets it to `false`.
* A change of a template only applies to the claims computed afterwards. No checksum covers the templates of the
  scopes: the claims already computed are kept, are not shown as `outdated`, and the recomputations skip them. To apply
  the change to an application, save its specific claims template with any change, such as an added space, then
  recompute its rights.
* A template that gives another claim, a claim of the wrong type, or no JSON object, or an `openid` template without a
  valid `sub`, puts the pair in error: `pairError` alert naming the scope and the claim.
* `sync-api` does not start when a standard scope has no template, when another scope is configured, or when a
  template, rendered with an empty payload, `allow` false and no roles, breaks these rules. The `sub` is only checked
  for each pair, since the empty payload has none.

---

## 🏷️ Key Configuration Domains

### 1. Database

Database configuration is distributed between `db.env`, `api.env`, `lemon.env`, and `superset.env`.

#### PostgreSQL JIT compilation

> 🚨 **Recommended: keep JIT compilation disabled for the connections of LinId API.**

**What it is.** PostgreSQL can compile parts of a query plan to native code with LLVM before running it (JIT, *Just-In-Time*
compilation). It decides from the **estimated cost** of the plan: above `jit_above_cost` (100 000 by default) it
compiles the expressions, above `jit_optimize_above_cost` and `jit_inline_above_cost` (500 000 by default) it also
optimizes and inlines them, which is much slower. The compiled code is never reused: each execution of the query pays
the compilation again. It pays off for analytical queries reading millions of rows.

**Why disable it.** The API queries views that run with the rights of their caller (`security_invoker`), so the
[Row-Level Security](../../../api/README.md#row-level-security) policies of every table they read are added to the
plan: hundreds of subplans, whose estimated cost easily reaches millions. PostgreSQL then compiles them on every query,
although they read a few rows:

| `GET /organizational-units` | JIT on (PostgreSQL default) | JIT off |
| --------------------------- | --------------------------- | ------- |
| Page query                  | ~500 ms                     | ~15 ms  |
| Count query                 | ~500 ms                     | ~15 ms  |

These times were measured with PostgreSQL 18 on 316 organizational units, and on the 16 units of a new database whose
statistics are not collected yet. Almost all of the time is compilation, and it grows with the size of the plan, not
with the data. Disabling JIT has no drawback for the short transactional queries of the API.

**How to disable it.** The default datasource URL of the API (`api/src/main/resources/application.yaml`) already
disables it for every connection of the API, and only for them (the Flyway migrations, sync-api and the other clients
keep the server setting):

```yaml
spring:
  datasource:
    url: jdbc:postgresql://${DATABASE_HOST}:${DATABASE_PORT}/${DATABASE_NAME}?options=-c%20jit=off
```

The PostgreSQL JDBC driver sends `options` to the server as a startup parameter when it opens a connection, like the
`PGOPTIONS` variable of `psql`. If you override
the datasource URL (with [`EXTERNAL_CONFIGURATION`](#%EF%B8%8F-overriding-yaml-configuration) or
`SPRING_DATASOURCE_URL`), keep `?options=-c%20jit=off`. Otherwise, disable it on the database side, with one of:

```sql
-- For the API user only
ALTER ROLE <DATABASE_USER> SET jit = off;
-- For every connection to the LinId database
ALTER DATABASE <DATABASE_NAME> SET jit = off;
```

or `jit = off` in `postgresql.conf` for the whole server. The `ALTER ROLE` and `ALTER DATABASE` settings apply to the
connections opened afterwards: restart the API.

**How to check it.** The URL option only applies to the connections of the API: in a `psql` session of
`DATABASE_USER`, `SHOW jit;` returns `off` only with one of the database-side settings above. Where `jit` is `off`,
`EXPLAIN (ANALYZE)` of a slow query shows no `JIT:` section. A `JIT:` section with an `Emission` time of hundreds of
milliseconds is the symptom of this issue.

### 2. Logging & Swagger

The API logging level and Swagger UI can be configured through `api.env`, and those of `sync-api` through
`sync-api.env`. The Swagger UI of `sync-api` requires the client certificate of the API, like its other endpoints.

### 3. SSL / HTTPS

SSL/TLS configuration is defined through `api.env` and `cert.env`.

### 4. OAuth2 / OIDC

OIDC configuration is provided through `api.env` and `local.env`.

Authentication is handled entirely by the **pre-configured LemonLDAP::NG** instance.

### 5. Apache Superset™

Apache Superset™ configuration is isolated in `superset.env` and includes:

* Metadata database configuration
* Administrator credentials
* Guest token broker configuration
* DataLake connection
* Dashboard configuration
* Embedding configuration

### 6. Open Policy Agent (OPA)

The API and `sync-api` communicate with OPA through `OPA_SERVER_URL`, in `api.env` and `sync-api.env`:

```text
OPA_SERVER_URL=http://opa:8181
```

### 7. Avatars

Avatar images uploaded through `POST /avatars/{entity}/{id}` are stored on the filesystem as
`{AVATAR_LOCATION}/{entity}/{id}.{AVATAR_EXTENSION}` and served by the front-end web server, which mounts the same
directory under `/avatars`. In this repository, that shared directory is `docker/avatars`, mounted in the `api`
container as `/app/avatars` and in the `ui` container as `/usr/share/nginx/html/avatars`.

In dev mode the two sides run natively: the API resolves `AVATAR_LOCATION` from the directory it is started in,
`api/`, hence the `../docker/avatars` value of `docker/dev/env/api.env`, and the Quasar dev server serves that same
directory under `/avatars`.

```text
AVATAR_LOCATION=/app/avatars
AVATAR_EXTENSION=png
AVATAR_MAX_SIZE=10
AVATAR_JPEG_QUALITY=0.9
AVATAR_MAX_PIXELS=16000000
```

`AVATAR_MAX_SIZE` feeds the Spring multipart limits (`spring.servlet.multipart`), so a larger upload is rejected
before it reaches the API: the file part is capped at that size, the request size left unbounded by default
(`SERVER_MAX_REQUEST_SIZE`, `-1` when unset) so a file of exactly the maximum size is not rejected for its
multipart overhead.

The uploaded files come from the users, so the API validates their content, not only their name: the real type is
detected from the bytes and checked against `AVATAR_EXTENSION`, the dimensions are bounded by `AVATAR_MAX_PIXELS`
before decoding, and the image is decoded and re-encoded from its pixels only, dropping metadata and anything
appended to the image data. The front-end web server also serves the
files without content sniffing (`X-Content-Type-Options: nosniff`) and fully sandboxed
(`Content-Security-Policy: default-src 'none'; sandbox`): an image carrying a script, such as an SVG, cannot run
anything when its URL is opened. Keep `AVATAR_EXTENSION` on an image format that cannot embed code, and mirror
those headers in any other web server put in front of the avatars.

### 8. Secrets — OpenBao

The API and `sync-api` can read their secrets at startup from the KV engine of [OpenBao](https://openbao.org) (or
HashiCorp Vault, whose API it shares), through Spring Cloud Vault, instead of receiving them as environment variables.
It is disabled by default (`VAULT_ENABLED=false`).

Each key of a secret is a property: a key named like a variable used as a `${...}` placeholder in the
`application.yaml` of the application (e.g. `DATABASE_PASSWORD`) replaces this variable, which must then be removed
from the `.env` file. A variable that is still set takes precedence over the key of the same name, even with an empty
value: a line kept as `DATABASE_PASSWORD=` replaces the key of OpenBao with an empty string. Other keys are ignored,
e.g. `SERVER_PORT` for `sync-api`, as are the `VAULT_*` variables and `EXTERNAL_CONFIGURATION`, read before OpenBao.

Each application reads two secrets, the second being shared by both:

* `<VAULT_KV_BACKEND>/<VAULT_APPLICATION_NAME>`: `secret/linid-api` or `secret/linid-sync-api` by default
* `<VAULT_KV_BACKEND>/<VAULT_DEFAULT_CONTEXT>`: `secret/linid` by default

A missing secret is ignored.

```bash
bao kv put secret/linid-api \
  DATABASE_PASSWORD=... DATABASE_ADMIN_PASSWORD=... SSL_KEY_PASSWORD=... SSL_TRUSTSTORE_PASSWORD=... \
  SUPERSET_PASSWORD=... SYNC_API_CLIENT_KEY_PASSWORD=...
bao kv put secret/linid-sync-api \
  DATABASE_PASSWORD=... DATABASE_ADMIN_PASSWORD=... LINID_DATABASE_PASSWORD=... \
  SSL_KEY_PASSWORD=... SSL_TRUSTSTORE_PASSWORD=...
```

The token (or the role of the `APPROLE` / `KUBERNETES` authentication) needs the `read` capability on both secrets,
even when the shared one does not exist: unlike a missing secret, a refused access (403) stops the startup. With the
KV version 2 engine, the policy targets the `data/` path, e.g. for `linid-api`:

```bash
bao policy write linid-api - <<EOF
path "secret/data/linid-api" { capabilities = ["read"] }
path "secret/data/linid"     { capabilities = ["read"] }
EOF
```

```text
VAULT_ENABLED=true
VAULT_URI=https://openbao:8200
VAULT_AUTHENTICATION=TOKEN
VAULT_TOKEN=...
```

| Variable                 | Description                                                   | Default                                |
| ------------------------ | ------------------------------------------------------------- | -------------------------------------- |
| `VAULT_ENABLED`          | Read the secrets from OpenBao                                 | `false`                                |
| `VAULT_URI`              | URL of OpenBao                                                | `https://openbao:8200`                 |
| `VAULT_AUTHENTICATION`   | Authentication method (`TOKEN`, `APPROLE`, `KUBERNETES`, ...) | `TOKEN`                                |
| `VAULT_TOKEN`            | Token, for the `TOKEN` authentication                         | —                                      |
| `VAULT_APPLICATION_NAME` | Name of the secret of the application                         | `linid-api` / `linid-sync-api`         |
| `VAULT_KV_BACKEND`       | Mount path of the KV engine                                   | `secret`                               |
| `VAULT_DEFAULT_CONTEXT`  | Name of the secret shared by both applications                | `linid`                                |

Any other `spring.cloud.vault.*` property can be set with its environment variable, for instance:

* `APPROLE` authentication: `SPRING_CLOUD_VAULT_APP_ROLE_ROLE_ID` and `SPRING_CLOUD_VAULT_APP_ROLE_SECRET_ID`
* `KUBERNETES` authentication: `SPRING_CLOUD_VAULT_KUBERNETES_ROLE`
* OpenBao certificate signed by a private CA: `SPRING_CLOUD_VAULT_SSL_TRUST_STORE` and
  `SPRING_CLOUD_VAULT_SSL_TRUST_STORE_PASSWORD`

The secrets are only read at startup: restart the application after changing them.

The startup stops when OpenBao cannot be reached or refuses the access, with an error naming OpenBao. A missing secret
(`secret/linid`) never stops the startup.

### 9. SUPER_ADMIN

The SUPER_ADMIN is declared through `LINID_SUPER_ADMIN_SUB`, in `api.env`: the account whose `external_id`, the `sub`
claim of its tokens, equals this value has every right. Nothing is written to the database. The global roles,
SUPER_ADMIN included, are not added to the tokens.

```text
LINID_SUPER_ADMIN_SUB=admin
```

* The account must already exist in LinId: a token matching no account is rejected with `401`. Creating this account
  on an empty database is not handled.
* Each transaction run for this account sets `linid.is_super_admin` to `true` in its Row-Level Security (RLS)
  context, read by the `is_super_admin()` SQL function.
* At each startup, while the variable is set, the API logs a warning naming the declared `external_id`.
* To revoke the role, for example once an administrators manager is named, remove the variable then restart the API:
  the account loses the role and the warning is no longer logged.

---

## 📝 Best Practices

* Store `.env` files securely, even with the secrets kept in OpenBao (see [Secrets — OpenBao](#8-secrets--openbao)):
  with the default `TOKEN` authentication, `VAULT_TOKEN` reads every secret of the application. In production, prefer
  the `APPROLE` or `KUBERNETES` authentication.
* Version control **only non-sensitive configuration templates**.
* Never use production credentials in development or demo environments.
* Use service-specific environment files rather than a single global `.env`.
* Use `EXTERNAL_CONFIGURATION` for application-specific YAML overrides.
* Document custom claims, roles, dashboards, and policies.
* Test configuration in a development/staging environment before production.

---

## ➡️ Next Steps

* Define **claims per application**:
  👉 [authentication/claims](../authentication/claims.md)

* Configure **application roles and policies**:
  👉 [advanced/policies](../../advanced/policies.md)

* Customize **UI / themes / i18n**:
  👉 [ui/theming](../ui/theming.md)
