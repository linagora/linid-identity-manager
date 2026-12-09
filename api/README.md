# LinID Identity Manager API

## Description

The **LINID Identity Manager API** provides management of user accounts, applications, roles, and organizational units within a company.
It is part of the **LinID** monorepo and serves as the central service for access control and authorization management for internal applications.

This API allows you to:

- Manage **user accounts**: create, update, activate, suspend, or delete accounts.
- Handle **applications**: register applications, manage their roles, and configure authentication types.
- Organize **organizational units (OUs)**: structure users and applications by departments or teams.
- Enforce **roles and permissions** within applications.

---

## Prerequisites

- Java 25+
- Maven 3.8+ (or use the included `./mvnw` wrapper)
- PostgreSQL 15+

---

## Build & Run

### Build

```bash
./mvnw clean package
```

### Run tests

```bash
./mvnw clean verify
```

### Run locally

```bash
./mvnw spring-boot:run
```

> All required environment variables must be set before running. See [Environment Variables](#environment-variables).

### Run the JAR

```bash
java -jar target/linid-identity-manager-api-0.1.0.jar
```

---

## API Documentation

When Swagger is enabled (`SWAGGER_ENABLED=true`), the full API documentation is available at:

```
https://localhost:8443/swagger-ui/index.html
```

---

## Security

The API uses **OAuth2 JWT** as a resource server (Spring Security). All endpoints except health, actuator, and Swagger are secured.

Authentication is configured via:

- `AUTH_ISSUER_URI`: OIDC issuer URI
- `AUTH_JWK_SET_URI`: JSON Web Key Set URI
- `AUTH_AUDIENCE`: expected `aud` claim of the access tokens, i.e. the audience declared for the API at the OIDC provider (not the client ID)
- `AUTH_JWT_EXPECTED_TYPE`: JOSE `typ` header required on access tokens (default `at+jwt`, compared case-insensitively); only change it if the OIDC provider issues another type. Leave the variable unset to use the default: an empty value is not the default and rejects every token

The `UserAuthenticationFilter` resolves the account whose `external_id` matches the `sub` claim of the JWT token and creates a `UserPrincipal` in the security context. The account is read through the `SECURITY DEFINER` SQL function `find_account_by_external_id()`, since no Row-Level Security (RLS) context can be set before the caller is known.
The `email` claim is never used to resolve the account: some OIDC providers let users change their own email address, whereas only the OIDC provider sets the subject.
The `external_id` is set when the account is created and cannot be changed afterwards through the API: `PUT /accounts/{id}` ignores it, since changing it would bind the account to another identity. A database administrator can still change it with SQL: see [Changing the External Identifier of an Account](../docs/configuration/authentication/oidc.md#-changing-the-external-identifier-of-an-account).
The subject is only as stable as the attribute the OIDC provider derives it from: see [Before a Real Deployment](../docs/configuration/authentication/oidc.md#-before-a-real-deployment).
When the token is valid but no account matches its `sub` claim, the API responds `401 Unauthorized` with a `WWW-Authenticate: Bearer` header, like any rejected bearer token, and logs a warning with the subject.

### SUPER_ADMIN

The SUPER_ADMIN is declared by configuration, never stored in the database: the account whose `external_id` (the `sub` claim of its tokens) equals `LINID_SUPER_ADMIN_SUB` has every right. The global roles, SUPER_ADMIN included, stay internal to the API and are not added to the tokens.

- The declared account must already exist, since a token matching no account gets a `401`.
- Each transaction run for this account sets `linid.is_super_admin` to `true` in its Row-Level Security (RLS) context, read by the `is_super_admin()` SQL function.
- At each startup, while the variable is set, the API logs a warning naming the declared `external_id`.
- To take the role away, for example once an administrators manager is named, remove the variable then restart the API: the account loses the role and the warning is no longer logged.

---

## Environment Variables

### Database

| Variable                  | Description                                                                                                                                                                                                              | Required |
| ------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | -------- |
| `DATABASE_HOST`           | PostgreSQL host                                                                                                                                                                                                          | Yes      |
| `DATABASE_PORT`           | PostgreSQL port                                                                                                                                                                                                          | Yes      |
| `DATABASE_NAME`           | Database name                                                                                                                                                                                                            | Yes      |
| `DATABASE_USER`           | Application database user, which must not be a superuser, own the database or the tables or have the `BYPASSRLS` attribute, and must be a member of `linid_runtime_role` (see [Row-Level Security](#row-level-security)) | Yes      |
| `DATABASE_PASSWORD`       | Application database password                                                                                                                                                                                            | Yes      |
| `DATABASE_ADMIN_USER`     | Admin user for Flyway migrations                                                                                                                                                                                         | Yes      |
| `DATABASE_ADMIN_PASSWORD` | Admin password for Flyway migrations                                                                                                                                                                                     | Yes      |

### Authentication

| Variable           | Description     | Required |
| ------------------ | --------------- | -------- |
| `AUTH_ISSUER_URI`  | OIDC issuer URI | Yes      |
| `AUTH_JWK_SET_URI` | JWK Set URI     | Yes      |
| `AUTH_AUDIENCE`    | Expected `aud`  | Yes      |
| `AUTH_JWT_EXPECTED_TYPE` | Required `typ` header (default `at+jwt`) | No |
| `LINID_SUPER_ADMIN_SUB` | `external_id` of the SUPER_ADMIN account, see [SUPER_ADMIN](#super_admin) | No |

### SSL

| Variable                  | Description                               | Required               |
| ------------------------- |-------------------------------------------|------------------------|
| `SSL_KEY_STORE`           | Path to keystore                          | Yes                    |
| `SSL_KEY_STORE_TYPE`      | Keystore type (`PKCS12` or `JKS`)         | No (default `PKCS12`)  |
| `SSL_KEY_PASSWORD`        | Password for private key and keystore     | Yes                    |
| `SSL_TRUSTSTORE_PATH`     | Path to truststore                        | Yes                    |
| `SSL_TRUSTSTORE_PASSWORD` | Truststore password                       | Yes                    |

### Sync API

The API calls `sync-api` with mutual TLS, presenting a client certificate to `sync-api` only. When `sync-api` does not
answer within the timeouts, it is considered unreachable and the API answers `503`.

| Variable                       | Description                                                           | Required   |
| ------------------------------ | --------------------------------------------------------------------- | ---------- |
| `SYNC_API_URL`                 | Base URL of `sync-api`                                                | Yes        |
| `SYNC_API_CLIENT_KEY_STORE`    | Path to the PKCS12 keystore of the client certificate                 | Yes        |
| `SYNC_API_CLIENT_KEY_PASSWORD` | Password for the client keystore and its key                          | Yes        |
| `SYNC_API_CONNECT_TIMEOUT`     | Maximum time to establish the connection to `sync-api`, as a duration | No (`5s`)  |
| `SYNC_API_READ_TIMEOUT`        | Maximum time to wait for the response of `sync-api`, as a duration    | No (`10s`) |

### Application

| Variable                         | Description                                  | Default                    |
| -------------------------------- | -------------------------------------------- | -------------------------- |
| `SWAGGER_ENABLED`                | Enable Swagger UI and API docs               | —                          |
| `LOGGING_LEVEL`                  | Root logging level                           | `INFO`                     |
| `I18N_EXTERNAL_PATH`             | Path to external i18n files                  | —                          |
| `I18N_MERGE_ORDER`               | i18n merge priority                          | `plugin,external,internal` |
| `PLUGIN_LOADER_PATH`             | Path to plugin JARs                          | —                          |
| `COPYRIGHT_MODE`                 | Copyright mode (`default`, `custom`, `none`) | `default`                  |
| `COPYRIGHT_CUSTOM`               | Custom copyright text                        | —                          |
| `EXTERNAL_CONFIGURATION`         | Path to external YAML config                 | —                          |
| `CLIENT_DATABASE_SCHEMA`         | Client Flyway schema                         | `public`                   |
| `CLIENT_DATABASE_MIGRATION_PATH` | Client Flyway migration path                 | —                          |

### OpenBao

The secrets can be read at startup from the KV engine of [OpenBao](https://openbao.org), or of HashiCorp Vault whose
API it shares, with Spring Cloud Vault. Each key of a secret is a property: a key named like a variable used as a
`${...}` placeholder in `application.yaml` (e.g. `DATABASE_PASSWORD`) replaces this variable, which can then be left
unset. Other keys are ignored, as are the `VAULT_*` variables and `EXTERNAL_CONFIGURATION`, read before
OpenBao. A variable that is set takes precedence over a key of the same name.

Two secrets are read: `<VAULT_KV_BACKEND>/<VAULT_APPLICATION_NAME>`, then `<VAULT_KV_BACKEND>/<VAULT_DEFAULT_CONTEXT>`
(`linid`), shared with `sync-api`. Any other `spring.cloud.vault.*` property can be set with its environment variable,
e.g. `SPRING_CLOUD_VAULT_APP_ROLE_ROLE_ID` and `SPRING_CLOUD_VAULT_APP_ROLE_SECRET_ID` for the `APPROLE` authentication,
or `SPRING_CLOUD_VAULT_SSL_TRUST_STORE` and `SPRING_CLOUD_VAULT_SSL_TRUST_STORE_PASSWORD` for an OpenBao certificate
signed by a private CA.

When OpenBao cannot be reached or refuses the access, the startup stops. A missing secret is ignored.

| Variable                 | Description                                                    | Default                |
| ------------------------ | -------------------------------------------------------------- | ---------------------- |
| `VAULT_ENABLED`          | Read the secrets from OpenBao                                  | `false`                |
| `VAULT_URI`              | URL of OpenBao                                                 | `https://openbao:8200` |
| `VAULT_AUTHENTICATION`   | Authentication method (`TOKEN`, `APPROLE`, `KUBERNETES`, ...)  | `TOKEN`                |
| `VAULT_TOKEN`            | Token, for the `TOKEN` authentication                          | —                      |
| `VAULT_APPLICATION_NAME` | Name of the secret of this application                         | `linid-api`            |
| `VAULT_KV_BACKEND`       | Mount path of the KV engine                                    | `secret`               |
| `VAULT_DEFAULT_CONTEXT`  | Name of the secret shared by both applications                 | `linid`                |

---

## Generate Certificates for HTTPS

The keystore and truststore are generated from the repository root, together with all
other development certificates:

```bash
task setup:certs:dev
```

This produces `src/main/resources/keystore.p12` (server certificate signed by the local
development CA) and `src/main/resources/truststore.jks` (trusting that CA).
See [docs/configuration/certificates](../docs/configuration/certificates.md) for details.

Set the keystore and truststore passwords in the corresponding environment variables.

---

## Database Migrations

The API uses **Flyway** for database migrations. Migration files are located in:

```
src/main/resources/db/migration/
```

Current migrations:

- `V1__init.sql` — pgcrypto extension, `update_timestamp()` trigger function
- `V2__create_table_audit.sql` — `audit_trigger_role` role, `audit` table and `f_audit()` trigger function
- `V3__create_table_accounts.sql` — `accounts` table with indexes, triggers, and comments

### Audit

The trigger function `f_audit()` records every change of an audited table in the `audit` table. To audit a table,
create its trigger in the migration that creates the table:

```sql
GRANT SELECT ON group_accounts TO audit_trigger_role;

CREATE TRIGGER tg_group_accounts_audit
    AFTER INSERT OR UPDATE OR DELETE
    ON group_accounts
    FOR EACH ROW
EXECUTE FUNCTION f_audit('group=grp_id', 'account=act_id');
```

The `payload` of each audit record holds:

- `row`: the changed row, or the deleted row for a `DELETE`
- `changed_by`: the account calling the API, read with `current_account_id()` from the RLS context of the transaction;
  for an `INSERT` or an `UPDATE` without any context (sync-api, SQL scripts), the account found in the `updated_by`
  column of the row, or in `created_by` when it is empty; `null` in the system context (OPA deployment scheduler) and
  for a `DELETE` without context, since the row only holds its last editor
- one entry per trigger argument `<key>=<column>`: the row referenced by the foreign key on `<column>`, without the
  columns listed after it with a `-` prefix, for instance `'application=app_id -script -configuration'`; `null` when
  `<column>` is empty, for instance the `group` and `application` entries of a manager of an organizational unit in
  the `managers` table

The audited table needs a single-column UUID primary key, stored in `record_id`. `f_audit()` runs as
`audit_trigger_role`, which reads the related rows: every audited table grants it `SELECT`, and its `BYPASSRLS`
attribute keeps the RLS policies of the audited tables from hiding the author and the related rows. Its search path is
set to `public, pg_temp`, so that a temporary table named `audit` cannot receive the audit records. Only
`audit_trigger_role`, its owner, can execute it, so that no database account can attach it to its own table to write
forged audit records. The account running the migrations must be a superuser, to give `BYPASSRLS` to
`audit_trigger_role` and to create the audit triggers.

### Row-Level Security

PostgreSQL Row-Level Security (RLS) restricts the rows each caller reads and writes. `DATABASE_USER` must not be a
superuser, own the tables or have the `BYPASSRLS` attribute, otherwise every policy is ignored: it must therefore differ
from `DATABASE_ADMIN_USER`, which creates the tables and so owns them. Nor may it own the database, whose owner owns
the `public` schema and could drop a table, then create it again without its policies. The account of `sync-api` in
the database (`LINID_DATABASE_USER`) has `BYPASSRLS`, since it computes the rights of every account.

`DATABASE_USER` must be a member of `linid_runtime_role`, which the migrations create when it does not exist: only its
members can run the `SECURITY DEFINER` functions below and `find_account_by_external_id()`, which the API calls to
authenticate its caller. Every `SECURITY DEFINER` function sets `search_path = public, pg_temp`, so that a temporary
table of the caller cannot take the place of a table it reads, and revokes `EXECUTE` from `PUBLIC`. New ones must do
the same.

At startup, `DatabaseUserCheck` checks that `DATABASE_USER` is not a superuser, has no `BYPASSRLS` attribute, owns
neither a table of the `public` schema, nor the database, nor this schema, directly or through one of its roles,
cannot create objects in this schema, and is a member of `linid_runtime_role`. The API refuses to start otherwise,
naming each condition that is not met.

The policies read the RLS context of the transaction (`current_account_id()`, `is_super_admin()` and the
`linid.super_admin_sub` variable), and these `SECURITY DEFINER` helper functions, which read the rows the caller may
not see:

- `has_global_role(VARIADIC TEXT[])`: whether the caller holds one of the given global roles
- `holds_administrator_role(UUID)`: whether an account is protected, i.e. is the declared SUPER_ADMIN or holds
  `ADMINISTRATORS_MANAGER` or a `*_ADMIN` global role; auditors are not protected
- `managed_organizational_units()`: the organizational units managed by the caller, with their descendants
- `managed_groups()`: the groups managed by the caller, directly or through a managed organizational unit, with their
  descendants

`V37__create_policies_accounts.sql` enables RLS on the account tables, with one policy per command. Whatever a policy
does not allow is denied, and a table with RLS returns no row when no context is set:

| Caller                                                                           | Read                                    | Create | Update                                                | Delete        |
| -------------------------------------------------------------------------------- | --------------------------------------- | ------ | ----------------------------------------------------- | ------------- |
| SUPER_ADMIN                                                                      | All                                     | All    | All                                                   | All           |
| `ACCOUNTS_ADMIN`                                                                 | All                                     | All    | Not protected                                         | Not protected |
| `ACCOUNTS_AUDITOR`, `ORGANIZATIONAL_UNITS_ADMIN`, `ORGANIZATIONAL_UNITS_AUDITOR` | All                                     | -      | -                                                     | -             |
| Manager of an organizational unit                                                | Attached to a managed unit              | -      | Attached to a managed unit, not protected             | -             |
| `GROUPS_ADMIN`, `GROUPS_AUDITOR`                                                 | Attached to a group                     | -      | -                                                     | -             |
| Manager of a group                                                               | Attached to a managed group             | -      | -                                                     | -             |
| Any user                                                                         | Own account                             | -      | -                                                     | -             |

- `accounts` follows this table. One attachment to a managed organizational unit is enough, whatever the other
  attachments of the account, and detaching the account takes the right away.
- `account_status` is read like the account. It is created and updated (suspension, deactivation, reactivation) like
  the account is updated, and deleted like the account: only the SUPER_ADMIN changes the status of a protected account.
- `account_payloads` has no policy: only `sync-api` reads and writes it.
- Recomputing the rights of an account (`POST /accounts/{id}/recompute-rights`) requires the right to update it: the
  API locks the account for update before calling `sync-api`, and answers `403 Forbidden` to a caller who can only
  read it.

An account the caller cannot read answers `404 Not Found`. An update or a deletion that a policy forbids matches no
row: the API answers `403 Forbidden`, with the key `error.access.denied`. A creation that a policy rejects fails in
the database for lack of privilege: the API answers `403 Forbidden` too, with the same key.
